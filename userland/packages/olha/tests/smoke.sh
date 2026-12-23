#!/bin/sh
#
#  olha 0.4.4 on-box acceptance smoke test for AMIX.
#  Usage: sh tests/smoke.sh
#
#  Run from the staged package directory after pkgadd. Keep to the
#  pre-POSIX Bourne shell subset used by AMIX.

OLHA=/opt/amix/bin/olha
LHA=/opt/amix/bin/lha
MAN_ALIAS=/opt/amix/man/1/lha
WHATIS=/opt/amix/man/whatis.d/olha
TMP=/tmp/olha-smoke.$$
PASS=0
FAIL=0
SKIP=0
PROGRAM_OK=yes

ok() {
    echo "RES ok $1"
    PASS=`expr "$PASS" + 1`
}

bad() {
    echo "RES FAIL $1"
    FAIL=`expr "$FAIL" + 1`
}

skip() {
    echo "RES SKIP $1"
    SKIP=`expr "$SKIP" + 1`
}

cleanup() {
    if [ "$FAIL" -eq 0 ]; then
        rm -rf "$TMP"
    else
        echo "RES logs $TMP"
    fi
}

if [ ! -x "$OLHA" ]; then
    bad "installed executable missing or not executable: $OLHA"
    echo "RES smoke FAIL $FAIL"
    exit 1
fi

if mkdir "$TMP"; then
    :
else
    bad "cannot create temporary directory: $TMP"
    echo "RES smoke FAIL $FAIL"
    exit 1
fi

trap 'cleanup' 0

# --- Installed commands and documentation aliases -----------------------
"$OLHA" --version > "$TMP/version.log" 2>&1
RC=$?
if [ "$RC" -eq 0 ] && grep '0.4.4' "$TMP/version.log" > /dev/null 2>&1; then
    ok "olha --version reports 0.4.4"
else
    bad "olha --version failed or did not report 0.4.4 (rc=$RC)"
fi

if [ -x "$LHA" ]; then
    "$LHA" --version > "$TMP/lha-version.log" 2>&1
    RC=$?
    if [ "$RC" -eq 0 ] && grep '0.4.4' "$TMP/lha-version.log" > /dev/null 2>&1; then
        ok "lha command alias runs the olha 0.4.4 executable"
    else
        bad "lha alias did not run olha 0.4.4 (rc=$RC)"
    fi
else
    bad "lha command alias missing or not executable: $LHA"
fi

cat > "$TMP/manual-alias.expected" <<'MANALIAS'
.so /opt/amix/man/1/olha
MANALIAS
if [ -r "$MAN_ALIAS" ] && cmp -s "$TMP/manual-alias.expected" "$MAN_ALIAS"; then
    ok "man lha page redirects to /opt/amix/man/1/olha"
else
    bad "man lha alias page is missing or does not contain the expected .so redirect"
fi

if [ -r "$WHATIS" ] && \
   grep 'olha(1)' "$WHATIS" > /dev/null 2>&1 && \
   grep 'lha(1)' "$WHATIS" > /dev/null 2>&1; then
    ok "whatis fragment indexes both olha(1) and lha(1)"
else
    bad "whatis fragment is missing one or both command names"
fi

if [ -r /opt/amix/doc/olha/LICENSE ]; then
    ok "upstream licence text is installed"
else
    bad "upstream licence text is missing: /opt/amix/doc/olha/LICENSE"
fi

# --- Archive create, list and integrity test -----------------------------
mkdir "$TMP/source" || {
    bad "cannot create source test directory"
    echo "RES smoke FAIL $FAIL"
    exit 1
}
mkdir "$TMP/source/nested" || {
    bad "cannot create nested source test directory"
    echo "RES smoke FAIL $FAIL"
    exit 1
}

cat > "$TMP/source/nested/payload with spaces.txt" <<'PAYLOAD'
olha AMIX smoke test
second line: archive member with spaces
PAYLOAD
cat > "$TMP/source/root.txt" <<'ROOTFILE'
root-level archive member
ROOTFILE

(
    cd "$TMP/source" || exit 1
    "$OLHA" c ../roundtrip.lha "nested/payload with spaces.txt" root.txt
) > "$TMP/create.log" 2>&1
RC=$?
if [ "$RC" -eq 0 ] && [ -s "$TMP/roundtrip.lha" ]; then
    ok "create command writes a non-empty LHA archive"
else
    bad "create command failed or did not write an archive (rc=$RC; see create.log)"
    PROGRAM_OK=no
fi

if [ "$PROGRAM_OK" = yes ]; then
    "$OLHA" l "$TMP/roundtrip.lha" > "$TMP/list.log" 2>&1
    RC=$?
    if [ "$RC" -eq 0 ] && \
       grep 'nested/payload with spaces.txt' "$TMP/list.log" > /dev/null 2>&1 && \
       grep 'root.txt' "$TMP/list.log" > /dev/null 2>&1; then
        ok "list command prints both archived member names"
    else
        bad "list command failed or omitted an expected member (rc=$RC; see list.log)"
    fi

    "$OLHA" t "$TMP/roundtrip.lha" > "$TMP/test.log" 2>&1
    RC=$?
    if [ "$RC" -eq 0 ]; then
        ok "test command validates the archive"
    else
        bad "test command rejected the newly created archive (rc=$RC; see test.log)"
    fi
else
    skip "list and integrity tests (archive creation failed)"
    skip "extraction and update tests (archive creation failed)"
fi

# --- Full-path and flat extraction; compare actual file contents ----------
if [ "$PROGRAM_OK" = yes ]; then
    mkdir "$TMP/full" || {
        bad "cannot create full-path extraction directory"
        PROGRAM_OK=no
    }
    if [ "$PROGRAM_OK" = yes ]; then
        (
            cd "$TMP/full" || exit 1
            "$OLHA" x ../roundtrip.lha
        ) > "$TMP/extract-x.log" 2>&1
        RC=$?
        if [ "$RC" -eq 0 ] && \
           cmp -s "$TMP/source/nested/payload with spaces.txt" \
                  "$TMP/full/nested/payload with spaces.txt" && \
           cmp -s "$TMP/source/root.txt" "$TMP/full/root.txt"; then
            ok "x extracts directory paths and preserves file contents"
        else
            bad "x extraction failed or extracted contents differ (rc=$RC; see extract-x.log)"
        fi
    fi

    mkdir "$TMP/flat" || {
        bad "cannot create flat extraction directory"
        PROGRAM_OK=no
    }
    if [ "$PROGRAM_OK" = yes ]; then
        (
            cd "$TMP/flat" || exit 1
            "$OLHA" e ../roundtrip.lha
        ) > "$TMP/extract-e.log" 2>&1
        RC=$?
        if [ "$RC" -eq 0 ] && \
           cmp -s "$TMP/source/nested/payload with spaces.txt" \
                  "$TMP/flat/payload with spaces.txt" && \
           cmp -s "$TMP/source/root.txt" "$TMP/flat/root.txt"; then
            ok "e extracts flat filenames and preserves file contents"
        else
            bad "e extraction failed or extracted contents differ (rc=$RC; see extract-e.log)"
        fi
    fi

    # --- Add and replace a member ----------------------------------------
    cat > "$TMP/source/added file.txt" <<'ADDED'
member added after archive creation
ADDED
    (
        cd "$TMP/source" || exit 1
        "$OLHA" a ../roundtrip.lha "added file.txt"
    ) > "$TMP/add.log" 2>&1
    RC=$?
    if [ "$RC" -eq 0 ]; then
        "$OLHA" l "$TMP/roundtrip.lha" > "$TMP/list-after-add.log" 2>&1
        LIST_RC=$?
        if [ "$LIST_RC" -eq 0 ] && \
           grep 'added file.txt' "$TMP/list-after-add.log" > /dev/null 2>&1; then
            ok "add command appends a member visible in the archive listing"
        else
            bad "added member is absent from the archive listing (rc=$LIST_RC; see list-after-add.log)"
        fi
    else
        bad "add command failed (rc=$RC; see add.log)"
    fi

    cat > "$TMP/source/nested/payload with spaces.txt" <<'REPLACEMENT'
olha AMIX smoke test replacement
updated member content
REPLACEMENT
    (
        cd "$TMP/source" || exit 1
        "$OLHA" a ../roundtrip.lha "nested/payload with spaces.txt"
    ) > "$TMP/replace.log" 2>&1
    RC=$?
    if [ "$RC" -eq 0 ]; then
        mkdir "$TMP/replaced" || RC=1
        if [ "$RC" -eq 0 ]; then
            (
                cd "$TMP/replaced" || exit 1
                "$OLHA" x ../roundtrip.lha
            ) > "$TMP/extract-replaced.log" 2>&1
            RC=$?
        fi
        if [ "$RC" -eq 0 ] && \
           cmp -s "$TMP/source/nested/payload with spaces.txt" \
                  "$TMP/replaced/nested/payload with spaces.txt"; then
            ok "add replaces an existing member with the updated contents"
        else
            bad "replacement member contents do not match (rc=$RC; see replace.log and extract-replaced.log)"
        fi
    else
        bad "replace command failed (rc=$RC; see replace.log)"
    fi

    # --- Delete a member and verify the resulting listing -----------------
    (
        cd "$TMP/source" || exit 1
        "$OLHA" d ../roundtrip.lha "added file.txt"
    ) > "$TMP/delete.log" 2>&1
    RC=$?
    if [ "$RC" -eq 0 ]; then
        "$OLHA" l "$TMP/roundtrip.lha" > "$TMP/list-after-delete.log" 2>&1
        LIST_RC=$?
        if [ "$LIST_RC" -eq 0 ] && \
           grep 'added file.txt' "$TMP/list-after-delete.log" > /dev/null 2>&1; then
            bad "delete command left the removed member in the archive"
        elif [ "$LIST_RC" -eq 0 ] && \
             grep 'nested/payload with spaces.txt' "$TMP/list-after-delete.log" > /dev/null 2>&1; then
            ok "delete removes the selected member and retains the other member"
        else
            bad "post-delete listing failed or retained member is missing (rc=$LIST_RC; see list-after-delete.log)"
        fi
    else
        bad "delete command failed (rc=$RC; see delete.log)"
    fi
fi

echo "RES smoke summary pass=$PASS fail=$FAIL skip=$SKIP"
if [ "$FAIL" -eq 0 ]; then
    echo "RES smoke PASS"
    exit 0
fi

echo "RES smoke FAIL $FAIL"
exit 1
