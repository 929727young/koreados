package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func fixture(t *testing.T) *receiver {
	t.Helper()
	base := t.TempDir()
	for _, path := range []string{"book/Downloads", "book/小说", "book/.pw-trash", "book/test.sdr", "documents/漫画", "documents/dictionaries", "documents/.KIOS"} {
		if err := os.MkdirAll(filepath.Join(base, path), 0755); err != nil {
			t.Fatal(err)
		}
	}
	for _, path := range []string{"book/小说/风雨 & 百分%.epub", "book/.pw-trash/old.epub", "book/test.sdr/data.pdf", "book/小说/.temp.epub", "book/小说/notes.json", "documents/My Clippings.txt", "documents/boot.sh", "documents/dictionaries/English.mobi", "documents/漫画/A VOL.1.cbz", "documents/B.mobi", "documents/.KIOS/old.epub"} {
		if err := os.WriteFile(filepath.Join(base, path), []byte("sample"), 0600); err != nil {
			t.Fatal(err)
		}
	}
	a := &receiver{root: filepath.Join(base, "book"), docs: filepath.Join(base, "documents"), host: "localhost", marker: filepath.Join(base, "status"), s: status{Key: "sample"}}
	a.updateDirs()
	return a
}
func query(a *receiver, verb, q, key, body string, headers map[string]string) *httptest.ResponseRecorder {
	r := httptest.NewRequest(verb, "http://localhost/sample"+q, strings.NewReader(body))
	for k, v := range headers {
		if k == "Host" {
			r.Host = v
		} else {
			r.Header.Set(k, v)
		}
	}
	if key != "" {
		r.Header.Set("X-KIOS", key)
	}
	w := httptest.NewRecorder()
	a.ServeHTTP(w, r)
	return w
}
func TestRestrictedLibrary(t *testing.T) {
	a := fixture(t)
	for p, expected := range map[string]string{"": "book|documents", "book": "Downloads|小说", "book/小说": "风雨 & 百分%.epub", "documents": "漫画|B.mobi", "documents/漫画": "A VOL.1.cbz"} {
		r := query(a, "GET", "?list="+url.QueryEscape(p), "", "", nil)
		var rows []fileRow
		if r.Code != 200 || json.Unmarshal(r.Body.Bytes(), &rows) != nil {
			t.Fatal(p, r.Code)
		}
		names := []string{}
		for _, v := range rows {
			names = append(names, v.Name)
		}
		if strings.Join(names, "|") != expected {
			t.Fatal(p, names)
		}
	}
	p := "book/小说/风雨 & 百分%.epub"
	r := query(a, "GET", "?get="+url.QueryEscape(p), "", "", map[string]string{"Range": "bytes=1-3"})
	if r.Code != 206 || r.Body.String() != "amp" || !strings.Contains(r.Header().Get("Content-Disposition"), "attachment") || a.s.Busy {
		t.Fatal("download", r.Code, r.Body)
	}
	for _, p := range []string{"book/../documents", "book/./小说", "book//小说", "documents/dictionaries", "documents/My Clippings.txt", "documents/boot.sh", "book/.pw-trash/old.epub", "book/test.sdr/data.pdf", "book/小说/notes.json", "documents/.KIOS/old.epub", "book\\..\\documents", "/mnt/us/book", "book/小说/.temp.epub", "book/小说/..", "documents/漫画/../B.mobi", "book/%2e%2e", "book/invalid\x00.pdf"} {
		for _, prefix := range []string{"?get=", "?list="} {
			if r := query(a, "GET", prefix+url.QueryEscape(p), "", "", nil); r.Code == 200 {
				t.Fatalf("unexpected access %s %s", prefix, p)
			}
		}
	}
	for k, v := range map[string]string{"Host": "elsewhere", "Origin": "http://other", "Sec-Fetch-Site": "cross-site"} {
		if r := query(a, "GET", "?list=book", "", "", map[string]string{k: v}); r.Code != 404 {
			t.Fatal(k, r.Code)
		}
	}
	if err := os.Symlink(a.docs, filepath.Join(a.root, "link")); err == nil {
		if _, ok := a.resolve("book/link/B.mobi", false); ok {
			t.Fatal("link")
		}
	}
	a.Lock()
	if r := query(a, "GET", "?list=book", "", "", nil); r.Code != 409 {
		t.Fatal("lock")
	}
	a.Unlock()
	for p, ok := range map[string]bool{"documents/漫画": true, "book/小说": true, "book/.pw-trash": false, "book/../documents": false, "book/test.sdr": false, "documents/dictionaries": false, "": false} {
		r := query(a, "POST", "?into="+url.QueryEscape(p)+"&name=vol.cbz", "upload", "PK\x03\x04pages", nil)
		if (r.Code == 200) != ok {
			t.Fatal(p, r.Code, r.Body)
		}
	}
}
func TestManagerProtocol(t *testing.T) {
	a := fixture(t)
	path := "book/小说/风雨 & 百分%.epub"
	fi, _ := os.Stat(filepath.Join(a.root, "小说", "风雨 & 百分%.epub"))
	cmd := command{Op: "move", Path: path, To: "documents/漫画", Size: fi.Size(), Time: fi.ModTime().Unix()}
	if !a.check(cmd) {
		t.Fatal("valid request")
	}
	for _, c := range []command{
		{Op: "purge"}, {Op: "purge-all"}, {Op: "trash", Path: path}, {Op: "mkdir", Path: "documents", Name: "../a"},
		{Op: "mkdir", Path: "documents", Name: "x.sdr"}, {Op: "restore", Path: path, ID: "item-1/2"},
		{Op: "rename", Path: path, Name: "a/b", Time: cmd.Time, Size: cmd.Size},
		{Op: "move", Path: path, To: "book/.pw-trash", Time: cmd.Time, Size: cmd.Size},
	} {
		if a.check(c) {
			t.Fatal("unexpected validation", c)
		}
	}
	for _, invalid := range []string{"{}", "[]", "{\"Op\":\"bin\",\"Ignored\":true}", "{\"Op\":\"bin\"}{}", "{\"Op\":\"purge\"}", strings.Repeat(" ", 9000)} {
		r := query(a, "POST", "", "files", invalid, nil)
		if r.Code != 400 {
			t.Fatal(r.Code)
		}
	}
	data, _ := json.Marshal(cmd)
	if r := query(a, "POST", "", "", string(data), nil); r.Code != 400 {
		t.Fatal("header")
	}
	prefix := a.marker + ".sample"
	done := make(chan *httptest.ResponseRecorder, 1)
	go func() { done <- query(a, "POST", "", "files", string(data), nil) }()
	var req envelope
	for i := 0; i < 120; i++ {
		d, e := os.ReadFile(prefix + ".req")
		if e == nil && json.Unmarshal(d, &req) == nil {
			break
		}
		time.Sleep(time.Millisecond * 10)
	}
	if req.Key != "sample" || req.Cmd != cmd || len(req.Request) != 16 {
		t.Fatal(req)
	}
	ans, _ := json.Marshal(outcome{Request: req.Request, OK: true})
	if e := os.WriteFile(prefix+".res", ans, 0600); e != nil {
		t.Fatal(e)
	}
	r := <-done
	if r.Code != 200 || !bytes.Contains(r.Body.Bytes(), []byte("true")) || a.s.Changes != 1 || a.s.Busy {
		t.Fatal(r.Code, a.s)
	}
	for _, ext := range []string{".req", ".res"} {
		if _, err := os.Stat(prefix + ext); !os.IsNotExist(err) {
			t.Fatal("stale file")
		}
	}
	if e := os.WriteFile(a.marker, nil, 0600); e != nil {
		t.Fatal(e)
	}
	a.live, _ = os.Stat(a.marker)
	os.Remove(a.marker)
	if r := query(a, "GET", "?get="+url.QueryEscape(path), "", "", nil); r.Code != 404 {
		t.Fatal("expired session")
	}
}

// Explicit local QA only. An external temporary fixture provides a synthetic
// reader. It never binds to Wi-Fi or to a user-supplied host.
func TestWebPreview(t *testing.T) {
	if os.Getenv("KIOS_WEB_TEST") != "fixture" {
		t.Skip("local interactive fixture only")
	}
	if _, e := os.Stat("test-only"); e != nil {
		t.Fatal(e)
	}
	marker := "local/transfer"
	// This server is run only inside a fresh checkout of the test fixture.
	root := "local/mnt/us/book"
	l := httptest.NewUnstartedServer(nil)
	host := l.Listener.Addr().String()
	l.Listener.Close()
	if !strings.HasPrefix(host, "127.0.0.1:") {
		t.Fatal(host)
	}
	if _, e := os.Stat(marker); e != nil {
		t.Fatal(e)
	}
	fmt.Println("LOCAL", host)
	serve(marker, root, host, false)
}

var _ http.Handler = (*receiver)(nil)
