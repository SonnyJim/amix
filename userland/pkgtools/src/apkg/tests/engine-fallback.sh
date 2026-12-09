#!/bin/bash
# engine-fallback.sh - the engine's pkgadd crashes while it lays the
# engine package itself (a power cut left its binaries with unwritten
# blocks): apkg says so in one line and lays APKGENG with the stock
# /usr/sbin/pkgadd, running it a second time when the first refuses the
# instance the cut left (the stock pkgadd removes it while refusing).
# Any other package, or a pkgadd that fails without a signal, or no stock
# pkgadd: no fallback, the failure stands.
#
# Copyright (c) 2026 Jussi Alanärä.  MIT license - see ../LICENSE.
#
# Fakes only (no engine needed).  Exit 0 all pass, 1 any failure.

SRC=$(cd "$(dirname "$0")/.." && pwd)
make -C "$SRC" host >/dev/null || { echo "host build failed"; exit 1; }
APKG=$SRC/apkg

WORK=$(mktemp -d)
[ -n "${KEEP:-}" ] && echo "work: $WORK" || trap 'rm -rf "${WORK:?}"' EXIT
pass=0; fail=0
check() {
    local what="$1"; shift
    if "$@"; then pass=$((pass + 1)); echo "  ok   $what"
    else fail=$((fail + 1)); echo "  FAIL $what"; echo "$OUT" | sed 's/^/       | /'; fi
}

R=$WORK/root
LOG=$WORK/calls.log
mkdir -p "$WORK/repo/pkgs" "$WORK/bin" "$R/etc" "$R/var/apkg" \
         "$R/var/sadm/install" "$R/var/sadm/pkg" "$R/usr/sbin"
: > "$R/var/sadm/install/contents"
for p in apkgeng-1.12.12 foo-1.0; do
    printf 'fake datastream %s\n' "$p" > "$WORK/repo/pkgs/$p.pkg"
done
md5of() { md5sum "$1" | cut -d' ' -f1; }
sizeof() { wc -c < "$1" | tr -d ' '; }
P=$WORK/repo/pkgs
cat > "$WORK/repo/catalog" <<EOF
#apkg-catalog 1
apkgeng|1.12.12|APKGENG|apkgeng-1.12.12.pkg|$(md5of $P/apkgeng-1.12.12.pkg)|$(sizeof $P/apkgeng-1.12.12.pkg)|none|base|the package engine
foo|1.0|FOO|foo-1.0.pkg|$(md5of $P/foo-1.0.pkg)|$(sizeof $P/foo-1.0.pkg)|none|base|a package
EOF
md5sum "$WORK/repo/catalog" > "$WORK/repo/catalog.md5"

# the engine's pkgadd: crashes (SIGBUS), fails (exit 1), or kills apkg
# with itself (a power cut: the journal stays)
cat > "$WORK/bin/pkgadd-crash" <<EOF
#!/bin/sh
echo "crash \$*" >> $LOG
kill -BUS \$\$
EOF
cat > "$WORK/bin/pkgadd-fail" <<EOF
#!/bin/sh
echo "fail \$*" >> $LOG
exit 1
EOF
cat > "$WORK/bin/pkgadd-cut" <<EOF
#!/bin/sh
echo "cut \$*" >> $LOG
for a; do p=\$a; done
mkdir -p "$R/var/sadm/pkg/\$p" && : > "$R/var/sadm/pkg/\$p/!I-Lock!"
kill -KILL \$PPID \$\$
EOF
cat > "$WORK/bin/pkgrm" <<EOF
#!/bin/sh
echo "pkgrm \$*" >> $LOG
exit 0
EOF
# the stock pkgadd: refuses a cut-short instance and removes it, as the
# 2.1c one does; installs otherwise
cat > "$WORK/stock-pkgadd" <<EOF
#!/bin/sh
echo "stock \$*" >> $LOG
for a; do p=\$a; done
if [ -f "$R/var/sadm/pkg/\$p/!I-Lock!" ]; then
    rm -rf "$R/var/sadm/pkg/\$p"
    echo "pkgadd: ERROR: previously terminated installation of <\$p>"
    exit 4
fi
mkdir -p "$R/var/sadm/pkg/\$p"
printf 'PKG=%s\nVERSION=1.12.12\n' "\$p" > "$R/var/sadm/pkg/\$p/pkginfo"
exit 0
EOF
chmod +x "$WORK/bin/"* "$WORK/stock-pkgadd"

conf() {    # conf <engine pkgadd>
    cat > "$R/etc/apkg.conf" <<EOF
repo=file://$WORK/repo
cachedir=$R/var/apkg/cache
pkgadd=$1
pkgrm=$WORK/bin/pkgrm
admin=$R/var/apkg/admin
EOF
}
reset() {
    rm -rf "${R:?}/var/sadm/pkg/"* "$R/var/apkg/txn"* "$R/usr/sbin/pkgadd" "$R/var/apkg/engsave"
    : > "$LOG"
}
calls() { grep -c "^$1 " "$LOG"; }
export APKG_ROOT=$R

conf "$WORK/bin/pkgadd-crash"
"$APKG" update > /dev/null 2>&1 || { echo "apkg update failed"; exit 1; }

echo "== engine fallback =="
# 1. install: crash, then the stock pkgadd lays it (one run: no instance)
reset; cp "$WORK/stock-pkgadd" "$R/usr/sbin/pkgadd"
OUT=$("$APKG" install apkgeng 2>&1); rc=$?
check "install: rc 0 after the fallback" [ $rc -eq 0 ]
check "install: one line names the crash and the stock pkgadd" \
    grep -q "^apkg: $WORK/bin/pkgadd-crash crashed (signal 7); installing APKGENG with $R/usr/sbin/pkgadd\$" <<< "$OUT"
check "install: no other line about the crash" eval '! grep -q "terminated abnormally" <<< "$OUT"'
check "install: the stock pkgadd ran once" [ "$(calls stock)" -eq 1 ]
check "install: APKGENG installed" [ -f "$R/var/sadm/pkg/APKGENG/pkginfo" ]

# 2. recover: a cut install leaves the journal and a cut-short instance;
#    recover's pkgadd crashes; the stock refuses, then installs
reset; cp "$WORK/stock-pkgadd" "$R/usr/sbin/pkgadd"
conf "$WORK/bin/pkgadd-cut"
sh -c '"$0" install apkgeng > /dev/null 2>&1; :' "$APKG"
check "cut: the journal stays" [ -f "$R/var/apkg/txn" ]
check "cut: the instance is cut short" [ -f "$R/var/sadm/pkg/APKGENG/!I-Lock!" ]
conf "$WORK/bin/pkgadd-crash"
: > "$LOG"
OUT=$("$APKG" recover 2>&1); rc=$?
check "recover: rc 0 after the fallback" [ $rc -eq 0 ]
check "recover: the fallback line" grep -q "crashed (signal 7); installing APKGENG with" <<< "$OUT"
check "recover: the records from before the step put back first" \
    grep -q "^apkg: the engine step was cut; restored the contents file" <<< "$OUT"
check "recover: so the stock pkgadd ran once, refusing nothing" [ "$(calls stock)" -eq 1 ]
check "recover: APKGENG installed, no lock" \
    eval '[ -f "$R/var/sadm/pkg/APKGENG/pkginfo" ] && [ ! -f "$R/var/sadm/pkg/APKGENG/!I-Lock!" ]'
check "recover: the journal is gone" [ ! -f "$R/var/apkg/txn" ]

# 2b. the same cut without the copy (removed by hand): the stock pkgadd
#     refuses the cut-short instance, then installs
reset; cp "$WORK/stock-pkgadd" "$R/usr/sbin/pkgadd"
conf "$WORK/bin/pkgadd-cut"
sh -c '"$0" install apkgeng > /dev/null 2>&1; :' "$APKG"
rm -rf "${R:?}/var/apkg/engsave"
conf "$WORK/bin/pkgadd-crash"
: > "$LOG"
OUT=$("$APKG" recover 2>&1); rc=$?
check "no copy: rc 0 after the fallback" [ $rc -eq 0 ]
check "no copy: the stock pkgadd ran twice (refusal, then install)" [ "$(calls stock)" -eq 2 ]
check "no copy: APKGENG installed, no lock" \
    eval '[ -f "$R/var/sadm/pkg/APKGENG/pkginfo" ] && [ ! -f "$R/var/sadm/pkg/APKGENG/!I-Lock!" ]'

# 3. another package: no fallback
reset; cp "$WORK/stock-pkgadd" "$R/usr/sbin/pkgadd"
OUT=$("$APKG" install foo 2>&1); rc=$?
check "foo: the failure stands (rc 4)" [ $rc -eq 4 ]
check "foo: the stock pkgadd not run" [ "$(calls stock)" -eq 0 ]
check "foo: the crash is reported with its signal" grep -q "pkgadd-crash terminated abnormally (signal 7)" <<< "$OUT"

# 4. no signal: no fallback
reset; cp "$WORK/stock-pkgadd" "$R/usr/sbin/pkgadd"
conf "$WORK/bin/pkgadd-fail"
OUT=$("$APKG" install apkgeng 2>&1); rc=$?
check "exit 1: the failure stands (rc 4)" [ $rc -eq 4 ]
check "exit 1: the stock pkgadd not run" [ "$(calls stock)" -eq 0 ]

# 5. no stock pkgadd: the crash stands
reset
conf "$WORK/bin/pkgadd-crash"
OUT=$("$APKG" install apkgeng 2>&1); rc=$?
check "no stock: the failure stands (rc 4)" [ $rc -eq 4 ]
check "no stock: no fallback line" eval '! grep -q "installing APKGENG with" <<< "$OUT"'
check "no stock: the crash is reported with its signal" grep -q "pkgadd-crash terminated abnormally (signal 7)" <<< "$OUT"

echo "== engine fallback: $pass passed, $fail failed =="
[ $fail -eq 0 ]
