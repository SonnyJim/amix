#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Jussi Alanärä <jussi@alanara.fi>
#
# run.sh - the engine puts what it writes on the disk before it commits it.
# On Amix ufs a rename reaches the disk at once and file data up to 60 s
# later, so a power cut after an install could leave laid files and the
# contents file with their new names and sizes and unwritten blocks.
# Builds a toy package in two versions, installs version 1, then version 2
# over it (so cppath writes a temporary and renames it), and removes it,
# all under strace into an alternate root, and checks that
#   - every laid file's temporary is fsynced before its rename,
#   - t.contents is fsynced before it is renamed over contents,
#   - the installed pkginfo is fsynced,
#   - a file a class action script laid (cp) is fsynced after the script.
# Needs strace and fakeroot; prints SKIP without them.  Called from
# build-host.sh.
set -eu
TOP="$(cd "$(dirname "$0")/../.." && pwd)"
BIN="$TOP/build-host/bin"
V="$TOP/build-host/var/sadm"
for t in strace fakeroot; do
	command -v $t > /dev/null || { echo "durable writes:    SKIP (no $t)"; exit 0; }
done

# a short root: libadm builds <root><vsadm>/pkg/<inst>/!I-Lock! in 256 bytes
R="$(mktemp -d /tmp/dur.XXXXXX)"
trap 'rm -rf "${R:?}"' EXIT
mkdir -p "$R/etc" "$R$V/install" "$R$V/pkg" "$R/var"
ln -s "$R$V" "$R/var/sadm"
printf 'root:x:0:0::/:/bin/sh\nbin:x:2:2::/:\nsys:x:3:3::/:\n' > "$R/etc/passwd"
printf 'root::0:root\nbin::2:root,bin\nsys::3:root,bin,sys\n' > "$R/etc/group"
: > "$R$V/install/contents"
printf 'mail=\ninstance=overwrite\npartial=nocheck\nrunlevel=nocheck\nidepend=nocheck\nrdepend=nocheck\nspace=nocheck\nsetuid=nocheck\nconflict=nocheck\naction=nocheck\nbasedir=default\n' > "$R/admin"

fail() { echo "durable writes: FAIL - $*"; exit 1; }
for v in 1 2; do	# version 2 changes the file's bytes and size
	mkdir -p "$R/src$v/usr/lib/durtoy" "$R/spool$v"
	printf 'durable toy %s\n' "$(printf "%0${v}0d" 0)" > "$R/src$v/usr/lib/durtoy/data.txt"
	printf 'class toy %s\n' $v > "$R/src$v/usr/lib/durtoy/cls.txt"
	printf 'PKG=DURTOY\nNAME=durable writes test\nARCH=m68k\nVERSION=%s\nCATEGORY=application\nCLASSES=none durcls\n' $v > "$R/pkginfo$v"
	printf 'while read s d; do cp "$s" "$d" || exit 2; done\nexit 0\n' > "$R/i.durcls"
	printf 'i pkginfo=%s\ni i.durcls=%s\nd none /usr/lib/durtoy 0755 root sys\nf none /usr/lib/durtoy/data.txt 0644 root sys\nf durcls /usr/lib/durtoy/cls.txt 0644 root sys\n' \
		"$R/pkginfo$v" "$R/i.durcls" > "$R/prototype$v"
	"$BIN/pkgmk" -o -r "$R/src$v" -f "$R/prototype$v" -d "$R/spool$v" DURTOY > /dev/null 2>&1 ||
		fail "pkgmk version $v"
done
run() {	# LOG CMD...: the command under strace, fsync/rename/open with fd paths
	local log=$1; shift
	fakeroot strace -f -y -qq -s 512 -o "$R/$log" \
		-e trace=fsync,fdatasync,rename,renameat,renameat2,sync,execve "$@" \
		< /dev/null > "$R/$log.out" 2>&1 || { cat "$R/$log.out"; fail "$* rc=$?"; }
}
run add1 "$BIN/pkgadd" -R "$R" -n -a "$R/admin" -d "$R/spool1" DURTOY
run add2 "$BIN/pkgadd" -R "$R" -n -a "$R/admin" -d "$R/spool2" DURTOY
run rm "$BIN/pkgrm" -R "$R" -n -a "$R/admin" DURTOY

# the overwrite: data.txt laid through a temporary in its own directory
grep -q 'rename.*"[^"]*/usr/lib/durtoy/[^"]*", "[^"]*/usr/lib/durtoy/data.txt"' "$R/add2" ||
	fail "add2: no temporary renamed over data.txt"
tmp="$(sed -n 's/.*rename[^"]*"\([^"]*\/usr\/lib\/durtoy\/[^"]*\)", "[^"]*\/usr\/lib\/durtoy\/data.txt".*/\1/p' "$R/add2" | head -1)"
grep -n "fsync([0-9]*<$tmp>" "$R/add2" > /dev/null || fail "add2: $tmp renamed without fsync"
fl="$(grep -n "fsync([0-9]*<$tmp>" "$R/add2" | head -1 | cut -d: -f1)"
rl="$(grep -n "rename.*\"$tmp\"" "$R/add2" | head -1 | cut -d: -f1)"
[ "$fl" -lt "$rl" ] || fail "add2: fsync of $tmp after its rename"

for log in add1 add2 rm; do
	grep -q 'fsync([0-9]*<[^>]*/install/t\.contents>' "$R/$log" ||
		fail "$log: t.contents not fsynced"
	fl="$(grep -n 'fsync([0-9]*<[^>]*/install/t\.contents>' "$R/$log" | tail -1 | cut -d: -f1)"
	rl="$(grep -n 'rename.*/install/t\.contents", "[^"]*/install/contents"' "$R/$log" | tail -1 | cut -d: -f1)"
	[ -n "$rl" ] || fail "$log: no rename of t.contents"
	[ "$fl" -lt "$rl" ] || fail "$log: t.contents renamed before its fsync"
done
grep -q 'fsync([0-9]*<[^>]*/pkginfo>' "$R/add1" || fail "add1: the installed pkginfo not fsynced"

# the class action script's file: fsynced after the script ran, a sync first
sl="$(grep -n 'execve([^)]*i\.durcls' "$R/add2" | head -1 | cut -d: -f1)"
[ -n "$sl" ] || fail "add2: i.durcls not run"
fl="$(grep -n 'fsync([0-9]*<[^>]*/usr/lib/durtoy/cls\.txt>' "$R/add2" | tail -1 | cut -d: -f1)"
[ -n "$fl" ] || fail "add2: cls.txt (laid by i.durcls) not fsynced"
[ "$fl" -gt "$sl" ] || fail "add2: cls.txt fsynced before i.durcls ran"
grep -q '^[0-9]* *sync()' "$R/add2" || fail "add2: no sync after the class action script"
n="$(grep -c 'fsync(' "$R/add2")"
echo "durable writes:    OK (laid file, class-script file, t.contents and pkginfo on the disk before commit; $n fsync in a re-install)"
