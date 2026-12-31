package main

import (
	"bytes"
	"encoding/json"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

// Wire names match io.legado.app.data.entities.BookProgress.
type progress struct {
	Name    string `json:"name"`
	Author  string `json:"author"`
	Index   int    `json:"durChapterIndex"`
	Offset  int    `json:"durChapterPos"`
	At      int64  `json:"durChapterTime"`
	Chapter string `json:"durChapterTitle"`
}
type entry struct {
	Name, Author, Chapter string
	Index                 int
	At                    int64
	Toc                   []string
}
type proposal struct {
	Local  entry
	Remote progress
	Jump   int // 1-based local table-of-contents index. Zero means unsafe.
	Auto   bool
	Folder string
}

var bid63 = regexp.MustCompile("^[0-9a-f]{16}$")

func safeName(s string) bool {
	return strings.TrimSpace(s) != "" && utf8.ValidString(s) && !strings.ContainsAny(s, "/\\") && strings.IndexFunc(s, unicode.IsControl) == -1
}
func norm(s string) string { return strings.Join(strings.Fields(s), "") }
func locate(toc []string, title string) int {
	match := 0
	for i, t := range toc {
		if norm(t) == norm(title) {
			if match != 0 {
				return 0
			}
			match = i + 1
		}
	}
	return match
}
func parseProgress(raw []byte) (progress, bool) {
	var p progress
	var fields map[string]json.RawMessage
	if len(raw) > 65536 || json.Unmarshal(raw, &fields) != nil || json.Unmarshal(raw, &p) != nil {
		return p, false
	}
	for _, k := range []string{"name", "author", "durChapterIndex", "durChapterPos", "durChapterTime", "durChapterTitle"} {
		if len(fields[k]) == 0 || string(fields[k]) == "null" {
			return p, false
		}
	}
	return p, safeName(p.Name) && safeName(p.Author) && norm(p.Chapter) != "" && p.Index >= 0 && p.Index < 1000000 && p.Offset >= 0 && p.Offset < 100000000 && p.At > 0 && p.At <= time.Now().Add(24*time.Hour).UnixMilli()
}
func small(name string) []byte {
	fi, e := os.Stat(name)
	if e != nil || fi.Size() > limit {
		return nil
	}
	b, _ := os.ReadFile(name)
	return b
}
func mode63() string {
	switch strings.TrimSpace(string(small("legado63.mode"))) {
	case "legado":
		return "legado/bookProgress/"
	case "root":
		return "bookProgress/"
	}
	return ""
}
func (d dav) share(id, folder string) string {
	if !bid63.MatchString(id) || folder == "" || folder != mode63() {
		return "off"
	}
	pre := "legado63/" + id
	data := small(pre + ".entry")
	var l entry
	if json.Unmarshal(data, &l) != nil || !safeName(l.Name) || !safeName(l.Author) || len(l.Name)+len(l.Author) > 235 || l.Index < 0 || l.Index >= len(l.Toc) || norm(l.Chapter) == "" || locate(l.Toc, l.Chapter) != l.Index+1 {
		return "metadata"
	}
	file := url.PathEscape(l.Name + "_" + l.Author + ".json")
	code, tag, raw := d.request("GET", folder+file, nil, "")
	var r progress
	if code == 200 {
		var ok bool
		r, ok = parseProgress(raw)
		if !ok || r.Name != l.Name || r.Author != l.Author {
			return "identity"
		}
	} else if code != 404 {
		return status(code)
	}
	if !bytes.Equal(small(pre+".entry"), data) || folder != mode63() {
		return "retry"
	}
	var base proposal
	json.Unmarshal(small(pre+".base"), &base)
	validBase := base.Folder == folder && base.Local.Name == l.Name && base.Local.Author == l.Author
	p := proposal{Local: l, Remote: r, Folder: folder}
	if code == 200 {
		p.Jump = locate(l.Toc, r.Chapter)
	}
	ack := func() string {
		if !bytes.Equal(small(pre+".entry"), data) {
			return "retry"
		}
		if write(pre+".base", encode(p)) != nil {
			return "local"
		}
		os.Remove(pre + ".offer")
		os.Remove(pre + ".prefer")
		return "matched"
	}
	// The Android character offset and the Kindle XPointer are independent.
	if code == 200 && p.Jump == l.Index+1 {
		return ack()
	}
	p.Auto = validBase && p.Jump == r.Index+1 && p.Jump > 0 && l.At == base.Local.At && base.Local.Index == l.Index && r.At > base.Remote.At
	preferred := bytes.Equal(small(pre+".prefer"), encode(p))
	canPush := validBase && code == 200 && r == base.Remote && l.Index != base.Local.Index && l.At > base.Local.At
	if code == 200 && (p.Jump == 0 || p.Jump != r.Index+1) {
		if write(pre+".offer", encode(p)) != nil {
			return "local"
		}
		return "edition"
	}
	if !preferred && !canPush {
		if write(pre+".offer", encode(p)) != nil {
			return "local"
		}
		if code == 404 {
			return "missing"
		}
		if p.Auto {
			return "incoming"
		}
		return "choose"
	}
	if code == 404 {
		tag = "*"
	} else {
		if tag == "" || strings.HasPrefix(tag, "W/") || tag == "*" {
			return "etag"
		}
		if write(pre+".backup", raw) != nil {
			return "local"
		}
	}
	next := progress{l.Name, l.Author, l.Index, 0, time.Now().UnixMilli(), l.Chapter}
	if next.At <= r.At {
		return "clock"
	}
	if mode63() != folder || !bytes.Equal(small(pre+".entry"), data) {
		return "retry"
	}
	code, _, _ = d.request("PUT", folder+file, encode(next), tag)
	if code < 200 || code >= 300 {
		return status(code)
	}
	p.Remote = next
	p.Jump = l.Index + 1
	p.Auto = false
	return ack()
}
func (d dav) shareQueue() {
	folder := mode63()
	if folder == "" {
		return
	}
	active := strings.TrimSpace(string(small("legado63/active")))
	list, _ := filepath.Glob("legado63/*.dirty")
	sort.Strings(list)
	ids := []string{}
	if bid63.MatchString(active) {
		ids = append(ids, active)
	}
	for _, path := range list {
		id := strings.TrimSuffix(filepath.Base(path), ".dirty")
		if bid63.MatchString(id) && id != active {
			ids = append(ids, id)
		}
	}
	for i, id := range ids {
		if i >= 4 || d.ctx.Err() != nil {
			break
		}
		pre := "legado63/" + id
		token := small(pre + ".dirty")
		result := d.share(id, folder)
		write(pre+".status", []byte(result))
		if id == active {
			write("legado63.status", []byte(result))
		}
		if result == "matched" && bytes.Equal(token, small(pre+".dirty")) {
			os.Remove(pre + ".dirty")
		}
	}
}
