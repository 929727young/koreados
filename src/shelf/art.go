package main

import (
	"archive/zip"
	"crypto/sha256"
	"encoding/xml"
	"fmt"
	"image"
	"image/jpeg"
	_ "image/png"
	"io"
	"net/url"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"strings"
)

var coverHashName = regexp.MustCompile(`^[0-9a-f]{24}\.(png|jpg)$`)

func keyFor(p string, size int64) string {
	h := sha256.Sum256([]byte(fmt.Sprintf("%s\n%d", p, size)))
	return fmt.Sprintf("%x", h[:12])
}

func smallXML(z *zip.Reader, n string, v any) bool {
	r, e := z.Open(n)
	if e != nil {
		return false
	}
	defer r.Close()
	return xml.NewDecoder(io.LimitReader(r, 2<<20)).Decode(v) == nil
}

func ref(base, rel string) string {
	r, _ := url.PathUnescape(strings.Split(rel, "#")[0])
	return path.Join(path.Dir(base), r)
}

type item struct {
	Id    string `xml:"id,attr"`
	Href  string `xml:"href,attr"`
	Props string `xml:"properties,attr"`
	Kind  string `xml:"media-type,attr"`
}

type meta struct {
	Name    string `xml:"name,attr"`
	Content string `xml:"content,attr"`
}

func embedded(p, dest string) bool {
	z, e := zip.OpenReader(p)
	if e != nil {
		return false
	}
	defer z.Close()
	var c struct {
		Files []struct {
			Path string `xml:"full-path,attr"`
		} `xml:"rootfiles>rootfile"`
	}
	if !smallXML(&z.Reader, "META-INF/container.xml", &c) || len(c.Files) == 0 {
		return false
	}
	opf := c.Files[0].Path
	var book struct {
		Items []item `xml:"manifest>item"`
		Meta  []meta `xml:"metadata>meta"`
	}
	if !smallXML(&z.Reader, opf, &book) {
		return false
	}
	id := ""
	for _, m := range book.Meta {
		if strings.EqualFold(m.Name, "cover") {
			id = m.Content
		}
	}
	best, rank := "", 0
	for _, it := range book.Items {
		if !strings.HasPrefix(it.Kind, "image/") || it.Kind == "image/svg+xml" {
			continue
		}
		priority := 0
		if strings.Contains(strings.ToLower(it.Href), "cover") {
			priority = 1
		}
		if strings.EqualFold(it.Id, "cover") {
			priority = 2
		}
		if id != "" && it.Id == id {
			priority = 3
		}
		if strings.Contains(it.Props, "cover-image") {
			priority = 4
		}
		if priority > rank {
			best, rank = ref(opf, it.Href), priority
		}
	}
	if best == "" {
		return false
	}
	r, e := z.Open(best)
	if e != nil {
		return false
	}
	cfg, _, e := image.DecodeConfig(io.LimitReader(r, 2<<20))
	r.Close()
	if e != nil || cfg.Height <= 0 || cfg.Width <= 0 || cfg.Width > 8000 || cfg.Height > 8000 || int64(cfg.Height)*int64(cfg.Width) > 10000000 {
		return false
	}
	r, e = z.Open(best)
	if e != nil {
		return false
	}
	defer r.Close()
	img, _, e := image.Decode(io.LimitReader(r, 12<<20))
	if e != nil {
		return false
	}
	if cfg.Width > 420 || cfg.Height > 630 {
		scale := max(float64(cfg.Width)/420, float64(cfg.Height)/630)
		out := image.NewGray(image.Rect(0, 0, max(1, int(float64(cfg.Width)/scale)), max(1, int(float64(cfg.Height)/scale))))
		for y := 0; y < out.Bounds().Dy(); y++ {
			for x := 0; x < out.Bounds().Dx(); x++ {
				out.Set(x, y, img.At(int(float64(x)*scale), int(float64(y)*scale)))
			}
		}
		img = out
	}
	if os.MkdirAll(filepath.Dir(dest), 0755) != nil {
		return false
	}
	f, e := os.CreateTemp(filepath.Dir(dest), "cover-*.part")
	if e != nil {
		return false
	}
	defer os.Remove(f.Name())
	e = jpeg.Encode(f, img, &jpeg.Options{Quality: 88})
	ce := f.Close()
	if e != nil || ce != nil {
		return false
	}
	os.Chmod(f.Name(), 0644)
	return os.Rename(f.Name(), dest) == nil
}

func cover(root, p string, size int64) string {
	base := root + "/KIOS/BookArt/" + keyFor(p, size)
	for _, ext := range []string{".png", ".jpg"} {
		if st, e := os.Stat(base + ext); e == nil && st.Size() > 0 {
			return base + ext
		}
	}
	if embedded(p, base+".jpg") {
		return base + ".jpg"
	}
	return ""
}

type gcResult struct {
	Status  string `json:"status"`
	Removed int    `json:"removed"`
	Bytes   int64  `json:"bytes"`
}

func gcCovers(root string) gcResult {
	artDir := root + "/KIOS/BookArt"
	entries, err := os.ReadDir(artDir)
	if err != nil {
		return gcResult{Status: "failed"}
	}
	keep := map[string]bool{}
	for _, row := range shelf(root) {
		if st, e := os.Stat(row.Path); e == nil {
			keep[keyFor(row.Path, st.Size())] = true
		}
	}
	for _, tr := range binList(root) {
		if st, e := os.Stat(root + "/book/.pw-trash/" + tr.ID + "/book.epub"); e == nil {
			keep[keyFor(tr.Path, st.Size())] = true
		}
	}
	res := gcResult{Status: "ok"}
	for _, e := range entries {
		if e.IsDir() {
			continue
		}
		name := e.Name()
		if !coverHashName.MatchString(name) {
			continue
		}
		hash := name[:24]
		if keep[hash] {
			continue
		}
		full := artDir + "/" + name
		var sz int64
		if info, ie := e.Info(); ie == nil {
			sz = info.Size()
		}
		if os.Remove(full) == nil {
			res.Removed++
			res.Bytes += sz
		}
	}
	return res
}
