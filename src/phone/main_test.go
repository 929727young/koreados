package main

import (
	"encoding/json"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestPhone(t *testing.T) {
	root := t.TempDir()
	marker := filepath.Join(root, "state")
	for _, d := range []string{"Downloads", "中文/小说", ".private", "test.sdr"} {
		if e := os.MkdirAll(filepath.Join(root, d), 0755); e != nil {
			t.Fatal(e)
		}
	}
	a := &receiver{root: root, marker: marker, host: "localhost", dirs: []string{"Downloads", ""}, s: status{Key: "sample"}}
	a.folders("", 1)
	if strings.Join(a.dirs, "|") != "Downloads||中文|中文/小说" {
		t.Fatal(a.dirs)
	}
	send := func(n, dir, body string, code int, short bool) {
		q := url.Values{"name": {n}, "dir": {dir}}
		req := httptest.NewRequest("POST", "http://localhost/sample?"+q.Encode(), strings.NewReader(body))
		req.Header.Set("X-KIOS", "upload")
		if short {
			req.ContentLength += 22
		}
		w := httptest.NewRecorder()
		a.ServeHTTP(w, req)
		if w.Code != code {
			t.Fatalf("%s: %d %s", n, w.Code, w.Body.String())
		}
	}
	book := "PK\x03\x04" + strings.Repeat("hello", 50000)
	send("云 & 月.epub", "中文/小说", book, 200, false)
	send("云 & 月.epub", "中文/小说", book+"x", 409, false)
	data, _ := os.ReadFile(filepath.Join(root, "中文/小说/云 & 月.epub"))
	if string(data) != book {
		t.Fatal("lost content")
	}
	send("漫画.cbz", "Downloads", book, 200, false)
	send("卷.pdf", "Downloads", "%PDF-1.7", 200, false)
	send("小说.epub", "", book, 200, false)
	send("错.epub", "", "bad", 400, false)
	send("错.sh", "", book, 400, false)
	send("错.epub", "../", book, 400, false)
	send("断线.epub", "", book, 400, true)
	files, _ := filepath.Glob(filepath.Join(root, ".kios-*"))
	if len(files) > 0 || a.s.Count != 4 || a.s.Busy {
		t.Fatal(files, a.s)
	}
	a.s.Comic = true
	send("卷.epub", "中文", book, 400, false)
	send("卷.mobi", "Downloads", strings.Repeat("x", 60)+"BOOKMOBI", 200, false)
}
func TestSession(t *testing.T) {
	root := t.TempDir()
	marker := filepath.Join(root, "status")
	os.WriteFile(marker, nil, 0600)
	ln, e := net.Listen("tcp4", "127.0.0.1:0")
	if e != nil {
		t.Fatal(e)
	}
	addr := ln.Addr().String()
	ln.Close()
	done := make(chan struct{})
	go func() { serve(marker, root, addr, false); close(done) }()
	var s status
	for i := 0; i < 80; i++ {
		time.Sleep(25 * time.Millisecond)
		b, _ := os.ReadFile(marker + ".json")
		if json.Unmarshal(b, &s) == nil {
			break
		}
	}
	if len(s.Key) != 16 {
		t.Fatal("missing link")
	}
	link := "http://" + addr + "/" + s.Key
	for _, u := range []string{link, link + "?dirs", link + "bad"} {
		r, e := http.Get(u)
		if e != nil {
			t.Fatal(e)
		}
		b, _ := io.ReadAll(r.Body)
		r.Body.Close()
		if (u == link && !strings.Contains(string(b), "选择文件并发送")) || (u == link+"?dirs" && !strings.Contains(string(b), "Downloads")) || (u == link+"bad" && r.StatusCode != 404) {
			t.Fatal(u, r.StatusCode)
		}
	}
	req, _ := http.NewRequest("POST", link+"?name=read.epub&dir=Downloads", strings.NewReader("PK\x03\x04content"))
	req.Header.Set("X-KIOS", "upload")
	go func() {
		prefix := marker + "." + s.Key
		var request envelope
		for i := 0; i < 200; i++ {
			raw, err := os.ReadFile(prefix + ".req")
			if err == nil && json.Unmarshal(raw, &request) == nil {
				b, _ := json.Marshal(outcome{Request: request.Request, OK: request.Cmd.Op == "reserve" && request.Cmd.Path == "book/Downloads/read.epub"})
				os.WriteFile(prefix+".res", b, 0600)
				return
			}
			time.Sleep(10 * time.Millisecond)
		}
	}()
	r, e := http.DefaultClient.Do(req)
	if e != nil {
		t.Fatal(e)
	}
	r.Body.Close()
	if r.StatusCode != 200 {
		t.Fatal(r.Status)
	}
	os.Remove(marker)
	select {
	case <-done:
	case <-time.After(3 * time.Second):
		t.Fatal("listener still alive")
	}
	if _, e := http.Get(link); e == nil {
		t.Fatal("listener still accessible")
	}
	if _, e := os.Stat(marker + ".json"); !os.IsNotExist(e) {
		t.Fatal("left status")
	}
}
