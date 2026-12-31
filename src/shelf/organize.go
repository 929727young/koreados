package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"unicode/utf8"
)

func destinations(root string) []string {
	base := root + "/book"
	out := []string{}
	filepath.WalkDir(base, func(p string, d fs.DirEntry, e error) error {
		if e != nil || !d.IsDir() {
			return nil
		}
		p = filepath.ToSlash(p)
		if strings.EqualFold(p, base+"/Downloads") || strings.HasPrefix(d.Name(), ".") || strings.HasSuffix(strings.ToLower(d.Name()), ".sdr") || strings.ContainsAny(d.Name(), "\r\n\t\\") {
			return filepath.SkipDir
		}
		out = append(out, p)
		return nil
	})
	sort.Strings(out)
	return out
}

func absent(p string) bool { _, e := os.Lstat(p); return os.IsNotExist(e) }
func side(p string) string { return strings.TrimSuffix(p, filepath.Ext(p)) + ".sdr" }

// Replace only quoted path fields. Publish the new file in a single rename.
func updatePath(p, key, old, next string) error {
	if absent(p) {
		return nil
	}
	st, e := os.Lstat(p)
	if e != nil || !st.Mode().IsRegular() {
		return errors.New("bad metadata")
	}
	data, e := os.ReadFile(p)
	if e != nil {
		return e
	}
	prefix := "[\"" + key + "\"] = "
	out := bytes.ReplaceAll(data, []byte(prefix+strconv.Quote(old)+","), []byte(prefix+strconv.Quote(next)+","))
	if bytes.Equal(out, data) {
		return nil
	}
	f, e := os.CreateTemp(filepath.Dir(p), ".organize-*")
	if e != nil {
		return e
	}
	defer os.Remove(f.Name())
	f.Chmod(st.Mode().Perm())
	_, e = f.Write(out)
	ce := f.Close()
	if e != nil {
		return e
	}
	if ce != nil {
		return ce
	}
	return os.Rename(f.Name(), p)
}

type mkdirResult struct {
	Status string `json:"status"`
	Path   string `json:"path,omitempty"`
}

func validFolderName(parent, root, name string) bool {
	if name == "" || name == "." || name == ".." {
		return false
	}
	if utf8.RuneCountInString(name) > 64 {
		return false
	}
	if strings.HasPrefix(name, ".") || strings.HasSuffix(strings.ToLower(name), ".sdr") {
		return false
	}
	if strings.ContainsAny(name, "/\\:\r\n\t*?\"<>|") {
		return false
	}
	if parent == root+"/book" && strings.EqualFold(name, "Downloads") {
		return false
	}
	return true
}

func makeFolder(root, parent, rawName string) mkdirResult {
	name := strings.TrimSpace(rawName)
	validParent := false
	for _, p := range destinations(root) {
		if p == parent {
			validParent = true
			break
		}
	}
	if !validParent || !realDir(root, parent) {
		return mkdirResult{Status: "folder"}
	}
	if !validFolderName(parent, root, name) {
		return mkdirResult{Status: "invalid"}
	}
	dst := parent + "/" + name
	if !absent(dst) {
		return mkdirResult{Status: "exists"}
	}
	if os.Mkdir(dst, 0755) != nil {
		return mkdirResult{Status: "failed"}
	}
	return mkdirResult{Status: "ok", Path: dst}
}

func organize(root, src, dir string) string {
	if !supported(root, src) || !(strings.HasPrefix(src, root+"/book/") || strings.HasPrefix(src, root+"/documents/Phone/")) {
		return "source"
	}
	valid := false
	for _, p := range destinations(root) {
		if p == dir {
			valid = true
			break
		}
	}
	if !valid || !realDir(root, dir) {
		return "folder"
	}
	if filepath.ToSlash(filepath.Dir(src)) == dir {
		return "same"
	}
	dst := dir + "/" + filepath.Base(src)
	info, e := os.Stat(src)
	if e != nil {
		return "source"
	}
	a, b := side(src), side(dst)
	has := !absent(a)
	if result := movePair(src, dst); result != "ok" {
		return result
	}
	if updatePath(root+"/koreader/history.lua", "file", src, dst) != nil {
		if os.Rename(dst, src) != nil {
			return "partial"
		}
		if has && os.Rename(b, a) != nil {
			return "partial"
		}
		return "failed"
	}
	for _, ext := range []string{".jpg", ".png"} {
		old := root + "/KIOS/BookArt/" + keyFor(src, info.Size()) + ext
		next := root + "/KIOS/BookArt/" + keyFor(dst, info.Size()) + ext
		if !absent(old) && absent(next) {
			os.Rename(old, next)
		}
	}
	if has && updatePath(b+"/metadata.epub.lua", "doc_path", src, dst) != nil {
		return "metadata"
	}
	return "ok"
}

func organizeCmd(args []string) error {
	enc := json.NewEncoder(os.Stdout)
	if len(args) == 1 && args[0] == "folders" {
		return enc.Encode(destinations(store))
	}
	if len(args) == 1 && args[0] == "bin" {
		return enc.Encode(binList(store))
	}
	valid := (len(args) == 3 && (args[0] == "move" || args[0] == "mkdir")) ||
		(len(args) == 2 && (args[0] == "trash" || args[0] == "restore" || args[0] == "purge")) ||
		(len(args) == 1 && (args[0] == "purge-all" || args[0] == "gc"))
	if !valid {
		return errors.New("invalid request")
	}
	lock := "/tmp/pw-book-organizing"
	if os.Mkdir(lock, 0700) != nil {
		if args[0] == "mkdir" {
			return enc.Encode(mkdirResult{Status: "busy"})
		}
		if args[0] == "purge-all" {
			return enc.Encode(purgeAllResult{Status: "busy"})
		}
		if args[0] == "gc" {
			return enc.Encode(gcResult{Status: "busy"})
		}
		return enc.Encode("busy")
	}
	defer os.Remove(lock)
	switch args[0] {
	case "mkdir":
		return enc.Encode(makeFolder(store, args[1], args[2]))
	case "move":
		return enc.Encode(organize(store, args[1], args[2]))
	case "purge-all":
		return enc.Encode(purgeAll(store))
	case "gc":
		return enc.Encode(gcCovers(store))
	default:
		return enc.Encode(binAction(store, args[0], args[1]))
	}
}

func movePair(src, dst string) string {
	a, b := side(src), side(dst)
	if !absent(dst) || !absent(b) {
		return "exists"
	}
	_, e := os.Stat(src)
	if e != nil {
		return "source"
	}
	has := !absent(a)
	if has {
		st, e := os.Lstat(a)
		if e != nil || !st.IsDir() {
			return "shared"
		}
		files, e := os.ReadDir(a)
		if e != nil {
			return "failed"
		}
		for _, f := range files {
			n := strings.ToLower(f.Name())
			if strings.HasPrefix(n, "metadata.") && !strings.HasPrefix(n, "metadata.epub.lua") {
				return "shared"
			}
		}
		if os.Rename(a, b) != nil {
			return "failed"
		}
	}
	if os.Rename(src, dst) != nil {
		if has && os.Rename(b, a) != nil {
			return "partial"
		}
		return "failed"
	}
	return "ok"
}
