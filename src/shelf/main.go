package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"strings"
	"time"
)

func runCmd(args []string) error {
	if len(args) == 0 {
		return errors.New("missing command")
	}
	enc := json.NewEncoder(os.Stdout)
	switch args[0] {
	case "shelf":
		if len(args) != 1 {
			return errors.New("invalid shelf request")
		}
		return enc.Encode(shelf(store))
	case "pick":
		if (len(args) != 2 && len(args) != 3) || !supported(store, args[1]) {
			return errors.New("invalid pick request")
		}
		art := ""
		if len(args) == 3 && validCoverPath(store, args[2]) {
			art = args[2]
		}
		return writeTicket(args[1], art)
	case "cover":
		if len(args) != 2 || !supported(store, args[1]) {
			return errors.New("invalid cover request")
		}
		st, e := os.Stat(args[1])
		if e != nil {
			return e
		}
		fmt.Println(cover(store, args[1], st.Size()))
		return nil
	case "take", "take-pair":
		if len(args) != 1 {
			return errors.New("invalid take request")
		}
		book, art, err := readTicket(store)
		if err != nil {
			return err
		}
		if args[0] == "take-pair" {
			if art == "" {
				if st, e := os.Stat(book); e == nil {
					art = cover(store, book, st.Size())
				}
			}
			fmt.Println(book)
			fmt.Println(art)
			return nil
		}
		fmt.Println(book)
		return nil
	case "folders", "mkdir", "move", "bin", "trash", "restore", "purge", "purge-all", "gc":
		return organizeCmd(args)
	default:
		return errors.New("invalid book request")
	}
}

func validCoverPath(root, p string) bool {
	if p == "" {
		return false
	}
	prefix := root + "/KIOS/BookArt/"
	if !strings.HasPrefix(p, prefix) {
		return false
	}
	name := strings.TrimPrefix(p, prefix)
	if strings.Contains(name, "/") || strings.HasPrefix(name, ".") {
		return false
	}
	low := strings.ToLower(name)
	if !strings.HasSuffix(low, ".png") && !strings.HasSuffix(low, ".jpg") {
		return false
	}
	st, e := os.Stat(p)
	return e == nil && st.Mode().IsRegular() && st.Size() > 0
}

func writeTicket(book, art string) error {
	f, e := os.CreateTemp("/tmp", "pw-read-")
	if e != nil {
		return e
	}
	defer os.Remove(f.Name())
	body := book
	if art != "" {
		body += "\n" + art
	}
	_, e = f.WriteString(body + "\n")
	ce := f.Close()
	if e != nil {
		return e
	}
	if ce != nil {
		return ce
	}
	return os.Rename(f.Name(), ticket)
}

func readTicket(root string) (string, string, error) {
	st, e := os.Lstat(ticket)
	if e != nil || !st.Mode().IsRegular() || st.Size() > 4096 || time.Since(st.ModTime()) > 90*time.Second {
		return "", "", errors.New("expired")
	}
	b, e := os.ReadFile(ticket)
	os.Remove(ticket)
	if e != nil {
		return "", "", e
	}
	lines := strings.Split(strings.ReplaceAll(string(b), "\r\n", "\n"), "\n")
	book := strings.TrimSpace(lines[0])
	if !supported(root, book) {
		return "", "", errors.New("invalid book")
	}
	art := ""
	if len(lines) > 1 {
		cand := strings.TrimSpace(lines[1])
		if validCoverPath(root, cand) {
			art = cand
		}
	}
	return book, art, nil
}

func main() {
	if e := runCmd(os.Args[1:]); e != nil {
		os.Exit(1)
	}
}
