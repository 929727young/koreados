package main

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

type trashed struct{ ID, Path string }

var validID = regexp.MustCompile("^item-[0-9]+$")
var entryStart = regexp.MustCompile(`^(\s*)\[[0-9]+\]\s*=\s*\{$`)

func realDir(root, p string) bool {
	if p != root && !strings.HasPrefix(p, root+"/") {
		return false
	}
	realRoot, re := filepath.EvalSymlinks(root)
	resolved, e := filepath.EvalSymlinks(p)
	st, se := os.Stat(p)
	if re != nil || e != nil || se != nil || !st.IsDir() {
		return false
	}
	return filepath.ToSlash(resolved) == filepath.ToSlash(realRoot)+strings.TrimPrefix(p, root)
}

func readItem(root, id string) (trashed, bool) {
	dir := root + "/book/.pw-trash/" + id
	if !validID.MatchString(id) || !realDir(root, dir) {
		return trashed{}, false
	}
	meta, err := os.Lstat(dir + "/original.txt")
	if err != nil || !meta.Mode().IsRegular() || meta.Size() > 4096 {
		return trashed{}, false
	}
	data, e := os.ReadFile(dir + "/original.txt")
	f, err := os.Lstat(dir + "/book.epub")
	return trashed{id, string(data)}, e == nil && bookPath(root, string(data)) && err == nil && f.Mode().IsRegular()
}

func binList(root string) []trashed {
	list := []trashed{}
	base := root + "/book/.pw-trash"
	if absent(base) {
		return list
	}
	if !realDir(root, base) {
		return nil
	}
	entries, err := os.ReadDir(base)
	if err != nil {
		return nil
	}
	for _, entry := range entries {
		if item, ok := readItem(root, entry.Name()); ok {
			list = append(list, item)
		}
	}
	sort.Slice(list, func(i, j int) bool { return list[i].ID < list[j].ID })
	return list
}

// Safely remove deleted book paths from KOReader's history.lua while preserving sequential indices.
func removeHistoryPaths(histPath string, targets map[string]bool) error {
	if len(targets) == 0 || absent(histPath) {
		return nil
	}
	st, e := os.Lstat(histPath)
	if e != nil || !st.Mode().IsRegular() {
		return nil
	}
	raw, e := os.ReadFile(histPath)
	if e != nil {
		return e
	}
	text := string(raw)
	eol := "\n"
	if strings.Contains(text, "\r\n") {
		eol = "\r\n"
		text = strings.ReplaceAll(text, "\r\n", "\n")
	}
	lines := strings.Split(text, "\n")

	retIdx := -1
	for i, ln := range lines {
		if strings.TrimSpace(ln) == "return {" {
			retIdx = i
			break
		}
	}
	if retIdx < 0 {
		return nil
	}

	type entry struct {
		indent string
		body   []string
		file   string
	}
	var entries []entry
	endIdx := -1
	i := retIdx + 1
	for i < len(lines) {
		trimmed := strings.TrimSpace(lines[i])
		if trimmed == "}" {
			endIdx = i
			break
		}
		m := entryStart.FindStringSubmatch(lines[i])
		if m == nil {
			return nil // unexpected format; do not modify
		}
		indent := m[1]
		var body []string
		fileVal := ""
		i++
		closed := false
		for i < len(lines) {
			if strings.TrimSpace(lines[i]) == "}," || strings.TrimSpace(lines[i]) == "}" {
				closed = true
				i++
				break
			}
			if fm := histFile.FindStringSubmatch(lines[i]); fm != nil {
				if u, ue := strconv.Unquote(fm[1]); ue == nil {
					fileVal = u
				}
			}
			body = append(body, lines[i])
			i++
		}
		if !closed {
			return nil
		}
		entries = append(entries, entry{indent: indent, body: body, file: fileVal})
	}
	if endIdx < 0 {
		return nil
	}

	var kept []entry
	changed := false
	for _, en := range entries {
		if en.file != "" && targets[en.file] {
			changed = true
			continue
		}
		kept = append(kept, en)
	}
	if !changed {
		return nil
	}

	var out []string
	out = append(out, lines[:retIdx+1]...)
	for idx, en := range kept {
		out = append(out, fmt.Sprintf("%s[%d] = {", en.indent, idx+1))
		out = append(out, en.body...)
		out = append(out, en.indent+"},")
	}
	out = append(out, lines[endIdx:]...)

	f, e := os.CreateTemp(filepath.Dir(histPath), ".history-*")
	if e != nil {
		return e
	}
	defer os.Remove(f.Name())
	f.Chmod(st.Mode().Perm())
	_, e = f.WriteString(strings.Join(out, eol))
	ce := f.Close()
	if e != nil {
		return e
	}
	if ce != nil {
		return ce
	}
	return os.Rename(f.Name(), histPath)
}

func purgeOne(root string, item trashed) (string, string) {
	base := root + "/book/.pw-trash"
	dir := base + "/" + item.ID
	src := dir + "/book.epub"
	st, _ := os.Stat(src)
	if os.Remove(src) != nil {
		return "failed", ""
	}
	if os.RemoveAll(side(src)) != nil {
		return "partial", ""
	}
	removedPath := ""
	if absent(item.Path) {
		removedPath = item.Path
		if st != nil {
			for _, ext := range []string{".png", ".jpg"} {
				os.Remove(root + "/KIOS/BookArt/" + keyFor(item.Path, st.Size()) + ext)
			}
		}
	}
	os.Remove(dir + "/original.txt")
	os.Remove(dir)
	return "ok", removedPath
}

type purgeAllResult struct {
	Status  string `json:"status"`
	Removed int    `json:"removed"`
	Failed  int    `json:"failed"`
}

func purgeAll(root string) purgeAllResult {
	items := binList(root)
	res := purgeAllResult{Status: "ok"}
	targets := map[string]bool{}
	for _, item := range items {
		st, p := purgeOne(root, item)
		if st == "ok" {
			res.Removed++
			if p != "" {
				targets[p] = true
			}
		} else {
			res.Failed++
		}
	}
	if len(targets) > 0 {
		removeHistoryPaths(root+"/koreader/history.lua", targets)
	}
	if res.Failed > 0 {
		res.Status = "partial"
	}
	return res
}

func binAction(root, action, value string) string {
	base := root + "/book/.pw-trash"
	if action == "trash" {
		if !supported(root, value) {
			return "source"
		}
		if !realDir(root, root+"/book") || os.MkdirAll(base, 0700) != nil || !realDir(root, base) {
			return "failed"
		}
		dir, e := os.MkdirTemp(base, "item-")
		if e != nil {
			return "failed"
		}
		dir = filepath.ToSlash(dir)
		if os.WriteFile(dir+"/original.txt", []byte(value), 0600) != nil {
			os.Remove(dir)
			return "failed"
		}
		result := movePair(value, dir+"/book.epub")
		if result != "ok" && result != "partial" {
			os.Remove(dir + "/original.txt")
			os.Remove(dir)
		}
		return result
	}
	item, ok := readItem(root, value)
	if !ok {
		return "source"
	}
	dir := base + "/" + item.ID
	src := dir + "/book.epub"
	switch action {
	case "restore":
		parent := filepath.ToSlash(filepath.Dir(item.Path))
		if !realDir(root, parent) {
			return "folder"
		}
		if result := movePair(src, item.Path); result != "ok" {
			return result
		}
		os.Remove(dir + "/original.txt")
		os.Remove(dir)
		return "ok"
	case "purge":
		st, removedPath := purgeOne(root, item)
		if st == "ok" && removedPath != "" {
			removeHistoryPaths(root+"/koreader/history.lua", map[string]bool{removedPath: true})
		}
		return st
	default:
		return "failed"
	}
}
