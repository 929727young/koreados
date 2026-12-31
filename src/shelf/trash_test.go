package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestKiosTrash(t *testing.T) {
	root := filepath.ToSlash(t.TempDir())
	book := root + "/book/测试.epub"
	put := func(p, s string) {
		t.Helper()
		if err := os.WriteFile(p, []byte(s), 0600); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.MkdirAll(side(book), 0700); err != nil {
		t.Fatal(err)
	}
	meta := side(book) + "/metadata.epub.lua"
	put(book, "old")
	put(meta, "progress")
	act := func(op, arg, want string) {
		t.Helper()
		if got := binAction(root, op, arg); got != want {
			t.Fatalf("%s got %s wanted %s", op, got, want)
		}
	}
	act("trash", book, "ok")
	if !absent(book) || !absent(meta) || len(binList(root)) != 1 {
		t.Fatal("move")
	}
	id := binList(root)[0].ID
	act("restore", id, "ok")
	if data, e := os.ReadFile(meta); e != nil || string(data) != "progress" {
		t.Fatal("restore")
	}
	act("trash", book, "ok")
	id = binList(root)[0].ID
	put(book, "new")
	act("restore", id, "exists")
	act("purge", "../", "source")
	act("purge", id, "ok")
	if data, _ := os.ReadFile(book); string(data) != "new" || len(binList(root)) != 0 {
		t.Fatal("replacement lost")
	}
}
