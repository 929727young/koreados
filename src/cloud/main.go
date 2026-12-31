package main

import (
	"bytes"
	"context"
	"crypto/tls"
	"crypto/x509"
	_ "embed"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"syscall"
	"time"
	"unicode/utf8"
)

//go:embed ca.pem
var ca []byte

const endpoint = "https://dav.jianguoyun.com/dav/PW6Reader/"
const limit = 4 << 20

type files map[string]string
type plan struct {
	Local, Target files
	Conflicts     int
}

var key = regexp.MustCompile(`^[0-9a-f]{16}\.(marks|pos)$`)
var field = regexp.MustCompile(`\["(type|address|username|password)"\]\s*=\s*("(?:[^"\\]|\\.)*")`)

func credentials(data []byte) (string, string) {
	for _, block := range bytes.Split(data, []byte("{")) {
		m := files{}
		for _, p := range field.FindAllSubmatch(block, -1) {
			m[string(p[1])], _ = strconv.Unquote(string(p[2]))
		}
		if m["type"] == "webdav" && strings.TrimSuffix(m["address"], "/") == "https://dav.jianguoyun.com/dav" && m["username"] != "" && m["password"] != "" {
			return m["username"], m["password"]
		}
	}
	return "", ""
}
func valid(k, v string) bool {
	if !utf8.ValidString(v) || strings.ContainsRune(v, 0) {
		return false
	}
	if k == "prefs.txt" {
		return len(v) > 0 && len(v) < 1024 && strings.HasPrefix(v, "font=")
	}
	if !key.MatchString(k) || len(v) > 410000 {
		return false
	}
	if v == "" {
		return strings.HasSuffix(k, ".marks")
	}
	lines := strings.Split(strings.TrimSuffix(v, "\n"), "\n")
	if len(lines) > 100 || (strings.HasSuffix(k, ".pos") && len(lines) != 1) {
		return false
	}
	for _, l := range lines {
		if len(l) > 4096 || !strings.HasPrefix(l, "/") || strings.ContainsAny(l, "\t\r") {
			return false
		}
	}
	return true
}
func decode(b []byte) (files, error) {
	var m files
	if len(b) > limit || json.Unmarshal(b, &m) != nil || m == nil {
		return nil, errors.New("invalid")
	}
	for k, v := range m {
		if !valid(k, v) {
			return nil, errors.New("invalid")
		}
	}
	return m, nil
}
func path(k string) string {
	if k == "prefs.txt" {
		return k
	}
	return filepath.Join("books", k)
}
func write(n string, b []byte) error {
	if e := os.WriteFile(n+".new", b, 0600); e != nil {
		return e
	}
	return os.Rename(n+".new", n)
}
func encode(m any) []byte { b, _ := json.Marshal(m); return b }
func snapshot() (files, error) {
	m := files{}
	items, e := os.ReadDir("books")
	if e != nil {
		return nil, e
	}
	names := []string{"prefs.txt"}
	for _, i := range items {
		if key.MatchString(i.Name()) && i.Type().IsRegular() {
			names = append(names, i.Name())
		}
	}
	for _, n := range names {
		b, e := os.ReadFile(path(n))
		if os.IsNotExist(e) {
			continue
		}
		if e != nil || !valid(n, string(b)) {
			return nil, errors.New("local")
		}
		m[n] = string(b)
	}
	return m, nil
}
func merge(local, remote, base files) plan {
	p := plan{local, files{}, 0}
	for k, v := range remote {
		p.Target[k] = v
	}
	for k, v := range local {
		r, exists := remote[k]
		old, known := base[k]
		switch {
		case !exists || r == v || known && old == r:
			p.Target[k] = v
		case known && old == v: // remote-only change
		default:
			p.Conflicts++ // Keep both versions, do not overwrite either side.
		}
	}
	return p
}
func apply() string {
	b, e := os.ReadFile("pending60.json")
	if e != nil {
		return "none"
	}
	var p plan
	if json.Unmarshal(b, &p) != nil || p.Local == nil || p.Target == nil {
		return "invalid"
	}
	now, e := snapshot()
	if e != nil {
		return "local"
	}
	if write("restore60.json", encode(now)) != nil {
		return "local"
	}
	// A book may have been open while the download ran. Never silently choose a winner.
	for k, v := range p.Target {
		if !valid(k, v) {
			return "invalid"
		}
		l, has := p.Local[k]
		cur, present := now[k]
		if (l != v || !has) && (has != present || l != cur) && cur != v {
			if write("conflict60.json", encode(plan{now, p.Target, 1})) != nil {
				return "local"
			}
			os.Remove("pending60.json")
			return "conflict"
		}
	}
	count := 0
	for k, v := range p.Target {
		if !valid(k, v) {
			return "invalid"
		}
		l, has := p.Local[k]
		cur, present := now[k]
		if l == v && has || has != present || l != cur {
			continue
		}
		if write(path(k), []byte(v)) != nil {
			return "local"
		}
		count++
	}
	if write("base60.json", encode(p.Target)) != nil {
		return "local"
	}
	os.Remove("pending60.json")
	return fmt.Sprintf("ok %d", count)
}

type dav struct {
	url, user, pass string
	c               *http.Client
	ctx             context.Context
}

func (d dav) request(method, name string, data []byte, etag string) (int, string, []byte) {
	req, e := http.NewRequestWithContext(d.ctx, method, d.url+name, bytes.NewReader(data))
	if e != nil {
		return 0, "", nil
	}
	req.SetBasicAuth(d.user, d.pass)
	if etag == "*" {
		req.Header.Set("If-None-Match", "*")
	} else if etag != "" {
		req.Header.Set("If-Match", etag)
	}
	if method == "PROPFIND" {
		req.Header.Set("Depth", "0")
	}
	if method == "PUT" {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, e := d.c.Do(req)
	if e != nil {
		return 0, "", nil
	}
	defer resp.Body.Close()
	b, e := io.ReadAll(io.LimitReader(resp.Body, limit+1))
	if e != nil {
		return 0, "", nil
	}
	return resp.StatusCode, resp.Header.Get("ETag"), b
}
func status(code int) string { return fmt.Sprintf("http%d", code) }
func (d dav) sync() string   { return d.resolve("") }
func (d dav) resolve(choice string) string {
	local, e := snapshot()
	if e != nil {
		return "local"
	}
	base := files{}
	if b, err := os.ReadFile("base60.json"); err == nil {
		base, e = decode(b)
		if e != nil {
			return "invalid"
		}
	} else if !os.IsNotExist(err) {
		return "local"
	}
	if choice == "close" && bytes.Equal(encode(local), encode(base)) {
		if info, err := os.Stat("ok60.time"); err == nil && time.Since(info.ModTime()) >= 0 && time.Since(info.ModTime()) < 5*time.Minute {
			return "ok"
		}
	}
	code, tag, raw := d.request("GET", "shelf.json", nil, "")
	remote := files{}
	// Jianguoyun returns 409 for GET of a child under a missing collection.
	// Never assume a 409 is an empty library without checking the parent.
	absent := false
	if code == 404 || code == 409 {
		folder, _, _ := d.request("PROPFIND", "", nil, "")
		switch folder {
		case 404:
			absent = true
		case 200, 207:
			if code == 409 {
				return "get409"
			}
		case 405, 501:
			if code == 409 {
				return "get409"
			}
			absent = true
		default:
			return status(folder)
		}
		code = 404
	}
	if code == 404 {
		if len(base) > 0 {
			return "missing"
		}
		if absent {
			code, _, _ = d.request("MKCOL", "", nil, "")
			if code == 409 {
				return "mkdir409"
			}
			if code != 201 && code != 405 && code != 200 {
				return status(code)
			}
		}
		tag = "*"
	} else if code == 200 {
		remote, e = decode(raw)
		if e != nil {
			return "invalid"
		}
	} else {
		return status(code)
	}
	p := merge(local, remote, base)
	if p.Conflicts > 0 && (choice == "device" || choice == "cloud") {
		previous, err := os.ReadFile("conflict60.json")
		if err == nil && bytes.Equal(previous, encode(p)) {
			if write("resolved60.json", previous) != nil {
				return "local"
			}
			if choice == "device" {
				for k, v := range local {
					if old, known := base[k]; known && old == v {
						continue
					}
					p.Target[k] = v
				}
			}
			p.Conflicts = 0
		}
	}
	if p.Conflicts > 0 {
		if write("conflict60.json", encode(p)) != nil {
			return "local"
		}
		return "conflict"
	}
	out := encode(p.Target)
	if len(out) > limit {
		return "large"
	}
	if !bytes.Equal(out, encode(remote)) || tag == "*" {
		if tag == "" || strings.HasPrefix(tag, "W/") {
			return "etag"
		}
		if len(remote) > 0 {
			now := time.Now().UTC()
			day := now.Format("20060102")
			previous, _ := os.ReadFile("backup60.day")
			if string(previous) != day {
				name := "backup-" + strconv.Itoa(int(now.Weekday())) + ".json"
				code, _, _ = d.request("PUT", name, raw, "")
				if code < 200 || code > 299 {
					return status(code)
				}
				write("backup60.day", []byte(day))
			}
		}
		code, _, _ = d.request("PUT", "shelf.json", out, tag)
		if code == 409 {
			return "put409"
		}
		if code < 200 || code > 299 {
			return status(code)
		}
	}
	if !bytes.Equal(encode(local), out) {
		if write("pending60.json", encode(p)) != nil {
			return "local"
		}
		return "pending"
	}
	if !bytes.Equal(encode(base), out) && write("base60.json", out) != nil {
		return "local"
	}
	return "ok"
}
func run(choice string) string {
	b, e := os.ReadFile("/mnt/us/koreader/settings/cloudstorage.lua")
	if e != nil {
		return "config"
	}
	u, p := credentials(b)
	if u == "" {
		return "config"
	}
	roots := x509.NewCertPool()
	if !roots.AppendCertsFromPEM(ca) {
		return "trust"
	}
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	client := &http.Client{Transport: &http.Transport{TLSClientConfig: &tls.Config{RootCAs: roots, MinVersion: tls.VersionTLS12}}, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	s := (dav{endpoint, u, p, client, ctx}).resolve(choice)
	if s == "ok" || s == "pending" || s == "conflict" {
		(dav{"https://dav.jianguoyun.com/dav/", u, p, client, ctx}).shareQueue()
	}
	return s
}
func main() {
	if os.Chdir("/mnt/us/KIOS/reader-v4") != nil {
		return
	}
	f, e := os.OpenFile("/var/tmp/pwcloud60.lock", os.O_CREATE|os.O_RDWR, 0600)
	if e != nil {
		return
	}
	defer f.Close()
	if syscall.Flock(int(f.Fd()), syscall.LOCK_EX|syscall.LOCK_NB) != nil {
		return
	}
	report := func(s string) { write("status60", []byte(fmt.Sprintf("%s %d", s, time.Now().Unix()))) }
	if len(os.Args) > 1 && os.Args[1] == "apply" {
		if s := apply(); s != "none" {
			report(s)
		}
		return
	}
	if _, e := os.Stat("pending60.json"); e == nil {
		return
	}
	report("busy")
	choice := ""
	if len(os.Args) > 1 {
		choice = os.Args[1]
	}
	s := run(choice)
	if s == "ok" && choice != "close" {
		write("ok60.time", []byte("1"))
	}
	report(s)
}
