#!/bin/sh
set -eu
cd /mnt/us/KIOS/BookArt
[ -x ./shelf ] || chmod +x shelf
exec ./shelf "$@"
