package main

import (
	"bytes"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"io"
	"mime"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
	"unicode/utf8"
)

// The virtual root has only two entries. No arbitrary filesystem paths are
// accepted from the browser, including paths to logs, scripts and sidecars.
type fileRow struct {
	Name   string `json:"name"`
	Folder bool   `json:"folder,omitempty"`
	Fixed  bool   `json:"fixed,omitempty"`
	Size   int64  `json:"size,omitempty"`
	Time   int64  `json:"time,omitempty"`
}
type command struct {
	Op, Path, To, Name, ID string
	Size, Time             int64
}
type envelope struct {
	Key, Request string
	Cmd          command
}
type outcome struct {
	Request string
	OK      bool
	Message string
	Items   []struct{ Path, ID string }
}

func (a *receiver) active() bool {
	if a.live == nil {
		return true
	} // direct unit calls
	now, err := os.Lstat(a.marker)
	return err == nil && now.Mode().IsRegular() && os.SameFile(a.live, now) && time.Since(now.ModTime()) < 30*time.Second
}
func (a *receiver) updateDirs() {
	a.dirs = []string{"Downloads"}
	if !a.s.Comic {
		a.dirs = append(a.dirs, "")
		a.folders("", 1)
	}
}
func partOK(s string) bool {
	return valid(s) && !strings.EqualFold(s, "dictionaries")
}
func fixed(p string) bool {
	p = strings.ToLower(p)
	return p == "book" || p == "documents" || p == "book/downloads" || p == "documents/phone" || p == "documents/downloads"
}
func validBook(p string) bool {
	leaf := p[strings.LastIndex(p, "/")+1:]
	if !valid(leaf) {
		return false
	}
	switch strings.ToLower(filepath.Ext(leaf)) {
	case ".epub", ".azw", ".azw3", ".mobi", ".cbz", ".pdf":
		return true
	case ".txt":
		return strings.HasPrefix(p, "book/")
	}
	return false
}

// Never normalize untrusted components. Reject '..', hidden files, .sdr,
// symlinks and non-regular files at every level, including the two base dirs.
func (a *receiver) resolve(p string, folder bool) (string, bool) {
	if len(p) > 3000 || strings.Count(p, "/") > 48 {
		return "", false
	}
	fields := strings.Split(p, "/")
	var current string
	switch fields[0] {
	case "book":
		current = a.root
	case "documents":
		current = a.docs
	default:
		return "", false
	}
	if current == "" || !realDir(current) || (!folder && (len(fields) < 2 || !validBook(p))) {
		return "", false
	}
	for i, part := range fields[1:] {
		if !partOK(part) {
			return "", false
		}
		current = filepath.Join(current, part)
		st, e := os.Lstat(current)
		if e != nil || (st.Mode()&os.ModeSymlink) != 0 {
			return "", false
		}
		if folder || i < len(fields)-2 {
			if !st.IsDir() {
				return "", false
			}
		} else if !st.Mode().IsRegular() {
			return "", false
		}
	}
	return current, true
}
func (a *receiver) listing(p string) ([]fileRow, bool) {
	out := []fileRow{}
	if p == "" {
		for _, r := range []string{"book", "documents"} {
			if _, ok := a.resolve(r, true); ok {
				out = append(out, fileRow{Name: r, Folder: true, Fixed: true})
			}
		}
		return out, true
	}
	f, ok := a.resolve(p, true)
	if !ok {
		return nil, false
	}
	entries, e := os.ReadDir(f)
	if e != nil {
		return nil, false
	}
	for _, d := range entries {
		n := d.Name()
		if !partOK(n) || d.Type()&os.ModeSymlink != 0 {
			continue
		}
		if !d.IsDir() && !validBook(p+"/"+n) {
			continue
		}
		info, err := d.Info()
		if err != nil || !info.IsDir() && !info.Mode().IsRegular() {
			continue
		}
		out = append(out, fileRow{Name: n, Folder: info.IsDir(), Fixed: fixed(p + "/" + n), Size: info.Size(), Time: info.ModTime().Unix()})
	}
	sort.SliceStable(out, func(i, j int) bool { return out[i].Folder && !out[j].Folder })
	return out, true
}
func (a *receiver) browse(w http.ResponseWriter, r *http.Request) {
	q, err := url.ParseQuery(r.URL.RawQuery)
	if err != nil || len(q) != 1 {
		http.Error(w, "地址不可用", 400)
		return
	}
	if len(q["list"]) == 1 {
		rows, ok := a.listing(q.Get("list"))
		if !ok {
			http.Error(w, "文件夹不存在或不在书库中", 404)
			return
		}
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		json.NewEncoder(w).Encode(rows)
		return
	}
	p, ok := a.resolve(q.Get("get"), false)
	if !ok || len(q["get"]) != 1 {
		http.NotFound(w, r)
		return
	}
	f, e := os.Open(p)
	if e != nil {
		http.NotFound(w, r)
		return
	}
	defer f.Close()
	info, e := f.Stat()
	if e != nil || !info.Mode().IsRegular() {
		http.NotFound(w, r)
		return
	}
	a.s.Busy = true
	a.s.Action = "下载到手机"
	a.publish()
	defer func() { a.s.Busy = false; a.s.Action = ""; a.publish() }()
	w.Header().Set("Content-Disposition", mime.FormatMediaType("attachment", map[string]string{"filename": info.Name()}))
	w.Header().Set("Content-Type", "application/octet-stream")
	http.ServeContent(w, r, info.Name(), info.ModTime(), f)
}

var binID = regexp.MustCompile("^(item-[0-9]{1,24}|media:[a-fA-F0-9]{16})$")

func (a *receiver) check(c command) bool {
	if c.Op == "bin" {
		return c.Path == "" && c.To == "" && c.Name == "" && c.ID == ""
	}
	if c.Op == "restore" {
		return binID.MatchString(c.ID) && c.Name == "" && c.To == "" && validBook(c.Path) && len(c.Path) <= 3000
	}
	folder := c.Op == "mkdir" || c.Op == "rmdir" || c.Op == "renameDir"
	p, ok := a.resolve(c.Path, folder)
	if !ok || c.ID != "" {
		return false
	}
	st, e := os.Lstat(p)
	if e != nil {
		return false
	}
	if c.Op != "mkdir" && (st.ModTime().Unix() != c.Time || !folder && st.Size() != c.Size) {
		return false
	}
	if folder && c.Op != "mkdir" && fixed(c.Path) {
		return false
	}
	switch c.Op {
	case "mkdir", "rename", "renameDir":
		return partOK(c.Name) && len(c.Name) <= 180 && c.To == ""
	case "move":
		_, ok = a.resolve(c.To, true)
		return ok && c.Name == "" && validBook(c.To+"/"+filepath.Base(p))
	case "trash", "rmdir":
		return c.Name == "" && c.To == ""
	}
	return false
}

// A single in-flight command is consumed by the foreground KIOS instance.
// The manager already owns in-memory highlights, stats and reading history.
// No web input reaches a shell and there is no web command for permanent purge.
func (a *receiver) manage(w http.ResponseWriter, r *http.Request) {
	b, e := io.ReadAll(io.LimitReader(r.Body, 8193))
	var c command
	d := json.NewDecoder(bytes.NewReader(b))
	d.DisallowUnknownFields()
	if e != nil || len(b) > 8192 || !utf8.Valid(b) || d.Decode(&c) != nil || d.Decode(&struct{}{}) != io.EOF || !a.check(c) {
		http.Error(w, "操作无效，或文件已变化，请刷新后重试", 400)
		return
	}
	if ans := a.exchange(w, r, c); ans != nil {
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		json.NewEncoder(w).Encode(ans)
	}
}
func (a *receiver) exchange(w http.ResponseWriter, r *http.Request, c command) *outcome {
	var e error
	var nonce [8]byte
	if _, e = rand.Read(nonce[:]); e != nil {
		http.Error(w, "会话初始化失败", 500)
		return nil
	}
	id := hex.EncodeToString(nonce[:])
	data, _ := json.Marshal(envelope{a.s.Key, id, c})
	prefix := a.marker + "." + a.s.Key
	in, out := prefix+".req", prefix+".res"
	if !a.active() {
		http.Error(w, "传书已结束", 410)
		return nil
	}
	if _, e = os.Lstat(prefix + ".work"); !os.IsNotExist(e) {
		http.Error(w, "上一项操作仍在进行，请刷新核对", 409)
		return nil
	}
	if _, e = os.Lstat(in); !os.IsNotExist(e) {
		http.Error(w, "上一个操作尚未结束", 409)
		return nil
	}
	os.Remove(out)
	temp, err := os.CreateTemp(filepath.Dir(a.marker), ".kios-req-")
	if err != nil {
		http.Error(w, "无法联系阅读器", 503)
		return nil
	}
	defer os.Remove(temp.Name())
	_, err = temp.Write(data)
	closed := temp.Close()
	if err != nil || closed != nil || !a.active() || os.Rename(temp.Name(), in) != nil {
		http.Error(w, "无法提交操作", 503)
		return nil
	}
	defer os.Remove(in)
	defer os.Remove(out)
	a.s.Seq++
	a.s.Action = "整理文件"
	a.s.Busy = true
	a.publish()
	defer func() { a.s.Busy = false; a.s.Action = ""; a.publish() }()
	ticker := time.NewTicker(70 * time.Millisecond)
	defer ticker.Stop()
	limit := time.NewTimer(20 * time.Second)
	defer limit.Stop()
	for {
		select {
		case <-ticker.C:
			if !a.active() {
				http.Error(w, "会话已结束，请核对书库", 410)
				return nil
			}
			if b, err := os.ReadFile(out); err == nil {
				var ans outcome
				if json.Unmarshal(b, &ans) != nil || ans.Request != id {
					http.Error(w, "请刷新核对操作结果", 502)
					return nil
				}
				if ans.OK && c.Op != "bin" && c.Op != "reserve" {
					a.s.Changes++
					if c.Op == "mkdir" || c.Op == "rmdir" || c.Op == "renameDir" {
						a.updateDirs()
					}
				}
				return &ans
			}
		case <-limit.C:
			http.Error(w, "阅读器未及时响应，请刷新核对结果", 504)
			return nil
		case <-r.Context().Done():
			return nil
		}
	}
}
