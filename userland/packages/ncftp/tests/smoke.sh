#!/bin/sh
#
#     sh tests/smoke.sh
#
# Run as root on Amix after installing NcFTP.
# The ncftp -? check verifies its usage, version and freeware banner.

BINDIR=/opt/amix/bin
MANDIR=/opt/amix/man
DOCDIR=/opt/amix/doc/ncftp
fails=0

check_exec() {
    if [ -x "$1" ]; then
        echo "RES ok $2 executable"
    else
        echo "RES FAIL $2 is missing or not executable"
        fails=`expr "$fails" + 1`
    fi
}

check_file() {
    if [ -f "$1" ]; then
        echo "RES ok $2 installed"
    else
        echo "RES FAIL $2 is missing"
        fails=`expr "$fails" + 1`
    fi
}

for name in ncftp ncftpbatch ncftpspooler ncftpbookmarks ncftpget ncftpls ncftpput
do
    check_exec "$BINDIR/$name" "$name"
done

for name in ncftp ncftpbatch ncftpspooler ncftpbookmarks ncftpget ncftpls ncftpput
do
    check_file "$MANDIR/1/$name" "$name(1)"
done

check_file "$MANDIR/whatis.d/ncftp" "NcFTP whatis index"
check_file "$DOCDIR/LICENSE.txt" "NcFTP licence"

# Check usage, version and upstream freeware identification without
# making a network connection.
out=`"$BINDIR/ncftp" '-?' 2>&1`
rc=$?
if [ "$rc" -eq 2 ] &&
    echo "$out" | grep 'Program version:' >/dev/null &&
    echo "$out" | grep 'NcFTP 3[.]2[.]7' >/dev/null &&
    echo "$out" | grep 'Library version:' >/dev/null &&
    echo "$out" | grep 'This is a freeware program' >/dev/null; then
    echo "RES ok ncftp usage, version and freeware identification"
else
    echo "RES FAIL ncftp usage/version check (exit $rc)"
    echo "$out"
    fails=`expr "$fails" + 1`
fi

if [ "$fails" -eq 0 ]; then
    echo "RES smoke PASS"
else
    echo "RES smoke FAIL $fails"
fi
exit "$fails"
