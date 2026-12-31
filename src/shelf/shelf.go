package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

const store = "/mnt/us"
const ticket = "/tmp/pw-reader.selection"

type bookRow struct {
	Path     string
	Cover    string
	Pct      int
	Incoming bool
	Rank     int
	stamp    int64
}

type cacheEntry struct {
	Size    int64  `json:"s"`
	Mod     int64  `json:"m"`
	MetaMod int64  `json:"mm"`
	Pct     int    `json:"p"`
	Cover   string `json:"c"`
	Checked bool   `json:"ok"`
}

type shelfCache struct {
	Version int                   `json:"v"`
	Books   map[string]cacheEntry `json:"b"`
}

var histFile = regexp.MustCompile("^[[:space:]]*\\[\"file\"\\][[:space:]]*=[[:space:]]*(\".*\"),?$")
var percent = regexp.MustCompile("^[[:space:]]*\\[\"percent_finished\"\\][[:space:]]*=[[:space:]]*([0-9.eE+-]+)")

func metaPath(path string) string {
	ext := filepath.Ext(path)
	return strings.TrimSuffix(path, ext) + ".sdr/metadata." + strings.ToLower(ext[1:]) + ".lua"
}

func progress(path string) int {
	f, err := os.Open(metaPath(path))
	if err != nil {
		return -1
	}
	defer f.Close()
	sc := bufio.NewScanner(f)
	sc.Buffer(make([]byte, 4096), 2<<20)
	for sc.Scan() {
		if m := percent.FindStringSubmatch(sc.Text()); m != nil {
			p, e := strconv.ParseFloat(m[1], 64)
			if e == nil && p >= 0 && p <= 1 {
				return int(p*100 + .5)
			}
		}
	}
	return -1
}

func bookPath(root, p string) bool {
	if p != filepath.ToSlash(filepath.Clean(p)) || !strings.EqualFold(filepath.Ext(p), ".epub") || strings.ContainsAny(p, "\r\n\t\\") {
		return false
	}
	if !(strings.HasPrefix(p, root+"/book/") || strings.HasPrefix(p, root+"/documents/Phone/") || filepath.ToSlash(filepath.Dir(p)) == root+"/documents") {
		return false
	}
	for _, s := range strings.Split(p, "/") {
		if strings.HasPrefix(s, ".") || strings.HasSuffix(s, ".sdr") {
			return false
		}
	}
	return true
}

func supported(root, p string) bool {
	if !bookPath(root, p) {
		return false
	}
	resolved, e := filepath.EvalSymlinks(p)
	realRoot, re := filepath.EvalSymlinks(root)
	if e != nil || re != nil || filepath.ToSlash(resolved) != filepath.ToSlash(realRoot)+strings.TrimPrefix(p, root) {
		return false
	}
	st, e := os.Stat(p)
	return e == nil && st.Mode().IsRegular()
}

func loadShelfCache(root string) map[string]cacheEntry {
	data, err := os.ReadFile(root + "/KIOS/BookArt/.shelf-cache.json")
	if err != nil {
		return map[string]cacheEntry{}
	}
	var c shelfCache
	if json.Unmarshal(data, &c) != nil || c.Version != 1 || c.Books == nil {
		return map[string]cacheEntry{}
	}
	return c.Books
}

func saveShelfCache(root string, books map[string]cacheEntry) {
	dir := root + "/KIOS/BookArt"
	if st, e := os.Stat(dir); e != nil || !st.IsDir() {
		return
	}
	data, err := json.Marshal(shelfCache{Version: 1, Books: books})
	if err != nil {
		return
	}
	f, err := os.CreateTemp(dir, ".shelf-cache-*.tmp")
	if err != nil {
		return
	}
	defer os.Remove(f.Name())
	_, werr := f.Write(data)
	cerr := f.Close()
	if werr != nil || cerr != nil {
		return
	}
	os.Chmod(f.Name(), 0644)
	os.Rename(f.Name(), dir+"/.shelf-cache.json")
}

func shelf(root string) []bookRow {
	ranks := map[string]int{}
	if f, err := os.Open(root + "/koreader/history.lua"); err == nil {
		sc := bufio.NewScanner(f)
		for sc.Scan() {
			if m := histFile.FindStringSubmatch(sc.Text()); m != nil {
				p, e := strconv.Unquote(m[1])
				if e == nil && ranks[p] == 0 {
					ranks[p] = len(ranks) + 1
				}
			}
		}
		f.Close()
	}

	prevCache := loadShelfCache(root)
	nextCache := make(map[string]cacheEntry, len(prevCache))
	dirty := false

	out := []bookRow{}
	names := map[string]bool{}
	for _, base := range []string{"/book", "/documents/Phone", "/documents"} {
		filepath.WalkDir(root+base, func(p string, d fs.DirEntry, err error) error {
			if err != nil {
				return nil
			}
			p = filepath.ToSlash(p)
			if d.Type()&fs.ModeSymlink != 0 {
				return nil
			}
			if d.IsDir() {
				if p != root+base && (base == "/documents" || strings.HasPrefix(d.Name(), ".") || strings.HasSuffix(d.Name(), ".sdr")) {
					return filepath.SkipDir
				}
				return nil
			}
			if !d.Type().IsRegular() || !bookPath(root, p) {
				return nil
			}
			info, e := d.Info()
			if e != nil {
				return nil
			}
			key := fmt.Sprintf("%s:%d", d.Name(), info.Size())
			if base == "/documents" && names[key] {
				return nil
			}
			names[key] = true

			size := info.Size()
			mod := info.ModTime().UnixNano()
			var mmod int64
			if mst, me := os.Stat(metaPath(p)); me == nil {
				mmod = mst.ModTime().UnixNano()
			}

			old, hit := prevCache[p]
			bookSame := hit && old.Size == size && old.Mod == mod

			var art string
			if bookSame && old.Checked {
				if old.Cover != "" {
					if st, se := os.Stat(old.Cover); se == nil && st.Size() > 0 {
						art = old.Cover
					} else {
						art = cover(root, p, size)
						dirty = true
					}
				}
			} else {
				art = cover(root, p, size)
				dirty = true
			}

			var pct int
			if bookSame && old.MetaMod == mmod {
				pct = old.Pct
			} else {
				pct = progress(p)
				dirty = true
			}

			nextCache[p] = cacheEntry{
				Size:    size,
				Mod:     mod,
				MetaMod: mmod,
				Pct:     pct,
				Cover:   art,
				Checked: true,
			}

			out = append(out, bookRow{
				Path:     p,
				Cover:    art,
				Pct:      pct,
				Incoming: strings.HasPrefix(p, root+"/book/Downloads/") || base == "/documents/Phone",
				Rank:     ranks[p],
				stamp:    mod,
			})
			return nil
		})
	}

	if len(nextCache) != len(prevCache) {
		dirty = true
	}
	if dirty {
		saveShelfCache(root, nextCache)
	}

	sort.Slice(out, func(i, j int) bool {
		if out[i].stamp == out[j].stamp {
			return out[i].Path < out[j].Path
		}
		return out[i].stamp > out[j].stamp
	})
	return out
}
