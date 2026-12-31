package main

import (
	"crypto/rand"
	_ "embed"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"time"
	"unicode/utf8"
)

//go:embed page.html
var page []byte

type status struct {
	IP, Key, Last, Error, Dir, Action, SavedTo string
	Seq, Changes                               int
	Busy, Comic, Media                         bool
	Percent, Count                             int
}
type receiver struct {
	sync.Mutex
	s                        status
	root, docs, marker, host string
	live                     os.FileInfo
	dirs                     []string
}

func (a *receiver) publish() {
	if !a.active() {
		return
	}
	data, _ := json.Marshal(a.s)
	if os.WriteFile(a.marker+".new", data, 0600) == nil {
		os.Rename(a.marker+".new", a.marker+".json")
	}
}
func valid(n string) bool {
	return len(n) > 0 && len(n) <= 210 && utf8.ValidString(n) && !strings.HasPrefix(n, ".") && !strings.HasSuffix(n, ".") && strings.TrimSpace(n) == n && !strings.HasSuffix(strings.ToLower(n), ".sdr") && !strings.ContainsAny(n, "/\\:*?\"<>|") && !strings.ContainsFunc(n, func(r rune) bool { return r < 32 || r == 127 })
}
func realDir(path string) bool { i, e := os.Lstat(path); return e == nil && i.IsDir() }
func (a *receiver) folders(rel string, depth int) {
	if depth > 6 || len(a.dirs) >= 250 {
		return
	}
	list, _ := os.ReadDir(filepath.Join(a.root, rel))
	for _, f := range list {
		if len(a.dirs) >= 250 {
			return
		}
		n := f.Name()
		if f.IsDir() && !strings.EqualFold(n, "dictionaries") && valid(n) && !strings.EqualFold(n, "Downloads") {
			sub := filepath.ToSlash(filepath.Join(rel, n))
			a.dirs = append(a.dirs, sub)
			a.folders(sub, depth+1)
		}
	}
}
func (a *receiver) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Cache-Control", "no-store")
	w.Header().Set("Referrer-Policy", "no-referrer")
	w.Header().Set("X-Frame-Options", "DENY")
	w.Header().Set("X-Content-Type-Options", "nosniff")
	w.Header().Set("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; img-src data:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
	w.Header().Set("Cross-Origin-Resource-Policy", "same-origin")
	if !a.active() || r.Header.Get("Sec-Fetch-Site") == "cross-site" || r.Host != a.host || r.URL.Path != "/"+a.s.Key || (r.Header.Get("Origin") != "" && r.Header.Get("Origin") != "http://"+a.host) {
		http.NotFound(w, r)
		return
	}
	if r.Method == "GET" && r.URL.RawQuery == "" {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Write(page)
		return
	}
	if !a.TryLock() {
		http.Error(w, "Kindle 正在处理其他文件，请稍后重试", 409)
		return
	}
	defer a.Unlock()
	if r.Method == "GET" {
		a.s.Seq++
		a.publish()
		if r.URL.RawQuery == "dirs" {
			w.Header().Set("Content-Type", "application/json")
			json.NewEncoder(w).Encode(a.dirs)
			return
		}
		a.browse(w, r)
		return
	}
	if r.Method == "POST" && r.Header.Get("X-KIOS") == "files" {
		a.manage(w, r)
		return
	}
	fail := func(s string) { http.Error(w, s, 400) }
	if r.Method != "POST" || r.Header.Get("X-KIOS") != "upload" {
		fail("请从传书页面上传")
		return
	}
	if r.ContentLength <= 0 || r.ContentLength > 1024*1024*1024 {
		fail("单个文件须大于 0 且不超过 1 GB")
		return
	}
	q, e := url.ParseQuery(r.URL.RawQuery)
	n, dir := q.Get("name"), q.Get("dir")
	if e != nil || !valid(n) {
		fail("请简化文件名")
		return
	}
	ext := strings.ToLower(filepath.Ext(n))
	switch ext {
	case ".epub", ".mobi", ".azw", ".azw3", ".pdf", ".cbz":
	default:
		fail("不支持此格式")
		return
	}
	where := "book"
	if dir != "" {
		where += "/" + dir
	}
	if q.Has("into") {
		if q.Has("dir") {
			fail("请指定一个目标文件夹")
			return
		}
		where = q.Get("into")
		if where == "book" {
			dir = ""
		} else if strings.HasPrefix(where, "book/") {
			dir = strings.TrimPrefix(where, "book/")
		}
	} else {
		found := false
		for _, d := range a.dirs {
			if dir == d {
				found = true
			}
		}
		if !found || (dir != "Downloads" && (a.s.Comic || ext != ".epub")) {
			fail("漫画请传到手机收书目录")
			return
		}
	}
	folder, ok := a.resolve(where, true)
	if !ok || !validBook(where+"/"+n) {
		fail("目录不可用")
		return
	}
	dst := filepath.Join(folder, n)
	if _, err := os.Lstat(strings.TrimSuffix(dst, filepath.Ext(dst)) + ".sdr"); !os.IsNotExist(err) {
		http.Error(w, "同名书籍已有旁注，请先改名", 409)
		return
	}
	absent := func() bool { _, err := os.Lstat(dst); return os.IsNotExist(err) }
	if !absent() {
		http.Error(w, "同名文件已存在，请改名", 409)
		return
	}
	// Do not bind a replacement upload to existing highlights or progress,
	// even when a previous copy has already moved into the recycle bin.
	if a.live != nil {
		res := a.exchange(w, r, command{Op: "reserve", Path: where + "/" + n})
		if res == nil {
			return
		}
		if !res.OK {
			http.Error(w, res.Message, 409)
			return
		}
	}
	tmp, err := os.CreateTemp(folder, ".kios-*.part")
	if err != nil {
		fail("无法创建文件，请检查空间")
		return
	}
	defer os.Remove(tmp.Name())
	defer tmp.Close()
	a.s.Busy = true
	a.s.Action = "上传"
	a.s.Percent = 0
	a.s.Error = ""
	a.publish()
	defer func() { a.s.Busy = false; a.s.Action = ""; a.publish() }()
	reject := func(msg string) { a.s.Error = msg; fail(msg) }
	buf := make([]byte, 65536)
	var size int64
	last := time.Now()
	for size < r.ContentLength {
		k, err := io.ReadFull(r.Body, buf[:min(int64(len(buf)), r.ContentLength-size)])
		if err != nil {
			reject("传输中断，请重试")
			return
		}
		if size == 0 {
			head := string(buf[:min(k, 8)])
			if ((ext == ".epub" || ext == ".cbz") && !strings.HasPrefix(head, "PK\x03\x04")) || (ext == ".pdf" && !strings.HasPrefix(head, "%PDF-")) || ((ext == ".mobi" || ext == ".azw" || ext == ".azw3") && (k < 68 || string(buf[60:68]) != "BOOKMOBI")) {
				reject("文件内容与格式不符")
				return
			}
		}
		if _, err = tmp.Write(buf[:k]); err != nil {
			reject("写入失败，请检查空间")
			return
		}
		size += int64(k)
		if time.Since(last) > time.Second {
			a.s.Percent = int(size * 100 / r.ContentLength)
			a.publish()
			last = time.Now()
		}
	}
	if tmp.Sync() != nil || tmp.Close() != nil || !a.active() || !absent() || os.Rename(tmp.Name(), dst) != nil {
		reject("保存失败，检查空间或重名")
		return
	}
	a.s.Count++
	a.s.Percent = 100
	a.s.Last = n
	a.s.Dir = dir
	a.s.SavedTo = where
	a.s.Media = ext != ".epub"
	fmt.Fprint(w, "已保存到 "+where)
}
func wifi() string {
	all, _ := net.Interfaces()
	for _, i := range all {
		if !(strings.HasPrefix(i.Name, "wlan") || strings.HasPrefix(i.Name, "wifi") || strings.HasPrefix(i.Name, "mlan") || i.Name == "eth0") {
			continue
		}
		addrs, _ := i.Addrs()
		for _, v := range addrs {
			ip, _, _ := net.ParseCIDR(v.String())
			if ip.To4() != nil && ip.IsGlobalUnicast() {
				return ip.String()
			}
		}
	}
	return ""
}
func main() {
	const marker = "/var/tmp/pw6lab-reader.lock/transfer"
	ip := wifi()
	if ip == "" {
		return
	}
	serve(marker, "/mnt/us/book", ip+":8088", len(os.Args) > 1 && os.Args[1] == "comic")
}
func serve(marker, root, host string, comic bool) {
	file, err := os.Lstat(marker)
	if err != nil || !file.Mode().IsRegular() {
		return
	}
	// Keep the unlinked Linux inode alive until the old listener exits.
	// A rapid close/reopen must never reactivate the previous QR code.
	if runtime.GOOS == "linux" {
		held, e := os.Open(marker)
		if e != nil {
			return
		}
		defer held.Close()
		current, e := held.Stat()
		if e != nil || !os.SameFile(file, current) {
			return
		}
	}
	ip, _, _ := net.SplitHostPort(host)
	var key [8]byte
	if _, err = rand.Read(key[:]); err != nil {
		return
	}
	a := &receiver{root: root, docs: filepath.Join(filepath.Dir(root), "documents"), live: file, marker: marker, host: host, dirs: []string{"Downloads"}, s: status{IP: ip, Key: hex.EncodeToString(key[:]), Comic: comic}}
	if !realDir(a.root) {
		return
	}
	dir := a.root + "/Downloads"
	if err = os.Mkdir(dir, 0755); err != nil && !realDir(dir) {
		return
	}
	ln, err := net.Listen("tcp4", a.host)
	if err != nil {
		time.Sleep(1200 * time.Millisecond)
		ln, err = net.Listen("tcp4", a.host)
		if err != nil {
			return
		}
	}
	a.host = ln.Addr().String()
	defer ln.Close()
	a.updateDirs()
	now, e := os.Stat(marker)
	if e != nil || !os.SameFile(file, now) {
		return
	}
	a.publish()
	defer func() {
		for _, suffix := range []string{".req", ".res", ".work"} {
			os.Remove(marker + "." + a.s.Key + suffix)
		}
		// A subsequent session owns its own status, even on rapid reopen.
		for _, suffix := range []string{".json", ".new"} {
			b, e := os.ReadFile(marker + suffix)
			var snap status
			if e == nil && json.Unmarshal(b, &snap) == nil && snap.Key == a.s.Key {
				os.Remove(marker + suffix)
			}
		}
	}()
	server := http.Server{Handler: a, WriteTimeout: 20 * time.Minute, ReadHeaderTimeout: 5 * time.Second, IdleTimeout: 20 * time.Second, ReadTimeout: 15 * time.Minute, MaxHeaderBytes: 8192}
	done := make(chan struct{})
	go func() { server.Serve(ln); close(done) }()
	for {
		select {
		case <-done:
			return
		case <-time.After(time.Second):
		}
		now, e := os.Stat(marker)
		if e != nil || !os.SameFile(file, now) || time.Since(now.ModTime()) > 30*time.Second {
			server.Close()
			a.Lock()
			a.Unlock()
			return
		}
	}
}
