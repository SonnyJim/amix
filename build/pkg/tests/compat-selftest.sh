#!/bin/sh
#
# compat-selftest.sh -- COMPAT (package.sh) through the real driver and the
# real cross compiler.
#
#     sh build/pkg/tests/compat-selftest.sh
#
# MIT licence, see LICENSE at the top of the repository.
# The symbols file must be what the pinned toolchain defines. Every member
# compiles, PIC too, and defines what its header says, with its test, strict.
# Then pkgbuild.sh builds small recipes: STYLE=configure links the archive by
# itself, the program holds the calls it lists, BUILD.txt and the notices name
# them, the prototype gets the notices' lines; and each thing the driver must
# refuse is refused. Needs the toolchains (the build container, or GCA and G14
# as layout.sh finds them). Exit 0 and "compat-selftest: PASS" last.

set -e

HERE=$(cd "$(dirname "$0")" && pwd)
AMIX_TOP=$(cd "$HERE/../../.." && pwd)
. "$AMIX_TOP/build/pkg/layout.sh"
export GCA G14 AMIX_PKGMGR AMIX_PKGMK AMIX_PKGTRANS AMIX_PM_SCAN060 AMIX_SYSTEM

T=$(mktemp -d "${TMPDIR:-/tmp}/compat.XXXXXX")
trap '[ -n "${COMPAT_KEEP:-}" ] || rm -rf -- "${T:?}"' EXIT
fail() { echo "compat-selftest: FAIL -- $*" >&2; exit 1; }
n=0
ok() { n=$((n + 1)); echo "  ok $n  $*"; }
META="python3 -I $AMIX_TOP/build/pkg/compatmeta"

if [ -z "${AMIX_HOSTTOOLS_BIN:-}" ]; then
	AMIX_HOSTTOOLS_BIN=$(sh "$AMIX_TOP/build/hosttools/build.sh") ||
		fail "the shared host tools did not build (build/hosttools/build.sh)"
fi
export AMIX_HOSTTOOLS_BIN

# recipe <name> <COMPAT> <TOOLCHAIN>: a configure-style recipe whose source
# is a program, prog.c, and whose configure keeps LIBS and CPPFLAGS as
# autoconf's does
recipe() {
	r=$T/recipes/$1
	mkdir -p "$r/src"
	cat > "$r/package.sh" <<EOP
NAME=$1
PKG=$1
VERSION=1.0
PKGREV=1
SUMMARY="a COMPAT test package"
DESC="A program that calls what Amix lacks."
CATEGORY=utility
SET=extra
LICENSE=MIT
SOURCE_EPOCH=1793303717
COMPAT="$2"
EOP
	cat > "$r/src/configure" <<'EOP'
#!/bin/sh
cat > Makefile <<EOM
CC = $CC
CPPFLAGS = $CPPFLAGS
LIBS = $LIBS
prog: prog.o
	\$(CC) \$(CFLAGS) -o prog prog.o \$(LIBS)
prog.o: prog.c
	\$(CC) \$(CPPFLAGS) \$(CFLAGS) -c prog.c
EOM
EOP
	chmod 755 "$r/src/configure"
	cat > "$r/src/prog.c" <<'EOP'
#include <sys/types.h>
#include <stdio.h>
#include <unistd.h>
#include <pwd.h>
int main(void) {
	struct passwd *pw = getpwnam("root");
	return pw == NULL || ftruncate(0, 5) != 0;
}
EOP
	cat > "$r/build.sh" <<'EOP'
stage() {
	mkdir -p "$DEST/opt/amix/bin"
	cp prog "$DEST/opt/amix/bin/prog"
}
EOP
	printf 'i pkginfo\nd none /opt 0755 root sys\nd none /opt/amix 0755 root sys\nd none /opt/amix/bin 0755 root sys\nf none /opt/amix/bin/prog 0755 root bin\n' > "$r/prototype"
}
# build <name> [VAR=value...]: the driver's output in $T/<name>.out
export AMIX_GCC14_BUILD_ROOT="$T/build"
build() {
	_b=$1; shift
	env "$@" sh "$AMIX_TOP/build/pkg/pkgbuild.sh" "$T/recipes/$_b" > "$T/$_b.out" 2>&1
}
must() { build "$1" || { tail -30 "$T/$1.out" >&2; fail "$2"; }; }
refused() {	# refused <name> <text> <what>
	if build "$1"; then fail "$3: built"; fi
	grep -F -- "$2" "$T/$1.out" >/dev/null || { tail -30 "$T/$1.out" >&2; fail "$3: not refused for it"; }
	ok "refused: $3"
}

# --- the members, with the environment a recipe has -----------------------------
(
	set +e
	AMIX_REPO_ROOT=$AMIX_TOP TOOLCHAIN=gcc14 AMIX_RECIPE_TOOLCHAINS=gcc14
	AMIX_PKG_COMMON=$AMIX_TOP/build/pkg/common
	. "$AMIX_PKG_COMMON/amix-env.sh" && . "$AMIX_PKG_COMMON/gates.sh" && . "$AMIX_PKG_COMMON/compat.sh" || exit 1
	sh "$AMIX_PKG_COMMON/compat/mksymbols" "$AMIX_GCC14_PREFIX" --check || exit 1
	COMMON=$AMIX_PKG_COMMON PKGDIR=$AMIX_TOP/build/pkg
	for VARIANT in static shared; do
		COMPAT=$($META names) BUILD=$T/members-$VARIANT
		mkdir -p "$BUILD"
		amix_compat_build || exit 1
		amix_gate_g14_fpu "$BUILD/amix-compat/libamixcompat.a" || exit 1
		[ $VARIANT = static ] || continue
		for c in $COMPAT; do
			$CC $AMIX_CFLAGS -Wall -Werror -include "$AMIX_GCC14_DECLS" $AMIX_COMPAT_CPPFLAGS \
				-o "$BUILD/test-$c" "$AMIX_PKG_COMMON/compat/tests/$c.c" $AMIX_COMPAT_LIB || exit 1
			"$NM" "$BUILD/test-$c" | grep " a amix_compat_$c\$" >/dev/null || {
				echo "the test of $c does not link the member" >&2; exit 1; }
		done
	done
) > "$T/members.out" 2>&1 || { cat "$T/members.out" >&2; fail "a member"; }
ok "compat/symbols is the pinned toolchain's; $($META names | wc -l) member(s) compile strict, PIC too, and link with their tests"

# --- a recipe that lists two ------------------------------------------------------
recipe cptok "ftruncate,pwgr"
must cptok "a configure-style recipe with COMPAT"
B=$T/build/cptok
grep "COMPAT in  /opt/amix/bin/prog: ftruncate pwgr" "$T/cptok.out" >/dev/null || fail "the line naming what the program holds"
[ "$(grep '^compat ' "$B/BUILD.txt")" = "$($META records ftruncate pwgr | sed 's/^/compat /')" ] || fail "BUILD.txt's compat lines"
N=/opt/amix/doc/cptok/COMPAT-NOTICES
cmp "$B/dest$N" - <<EOP || fail "the notices"
$($META notices ftruncate pwgr)
EOP
for l in "d none /opt/amix/doc 0755 root sys" "d none /opt/amix/doc/cptok 0755 root sys" "f none $N 0644 root sys"; do
	grep -x "$l" "$B/pkgwork/prototype" >/dev/null || fail "no prototype line: $l"
done
[ "$(grep -c '^d none /opt 0755' "$B/pkgwork/prototype")" = 1 ] || fail "/opt is on two prototype lines"
strings "$T/build/pkg/cptok-1.0-1.pkg" | grep "cptok/COMPAT-NOTICES" >/dev/null || fail "the datastream has no notices"
! "$G14/prefix/bin/m68k-elf-nm" "$B/dest/opt/amix/bin/prog" 2>/dev/null | grep amix_compat_ || fail "a mark is left in the shipped program"
ok "STYLE=configure links the calls by itself; BUILD.txt, the notices and their prototype lines; no mark in the shipped program"
cp "$T/build/pkg/cptok-1.0-1.pkg" "$T/first.pkg"
rm -rf -- "${T:?}/build"
must cptok "the second build"
cmp "$T/first.pkg" "$T/build/pkg/cptok-1.0-1.pkg" || fail "two builds differ"
ok "built twice, the same bytes"

recipe cptnone ""
must cptnone "the same recipe without COMPAT"
[ ! -e "$T/build/cptnone/amix-compat" ] && ! grep -i 'compat in\|^compat ' "$T/cptnone.out" "$T/build/cptnone/BUILD.txt" >/dev/null ||
	fail "a recipe without COMPAT has some of it"
ok "a recipe without COMPAT has none of it"

# --- what is refused ------------------------------------------------------------------
recipe cptdead "ftruncate pwgr"
sed -i 's/ || ftruncate(0, 5) != 0//' "$T/recipes/cptdead/src/prog.c"
refused cptdead "COMPAT lists ftruncate, but no staged program" "a listed call that nothing calls"
recipe cptso "pwgr"
sed -i 's/-o prog prog.o/-shared -fPIC -o prog prog.o/' "$T/recipes/cptso/src/configure"
sed -i 's/ || ftruncate(0, 5) != 0//' "$T/recipes/cptso/src/prog.c"
refused cptso "is a shared library and holds pwgr, which is for programs only" "a call that keeps state in a shared library"
recipe cptstrip "pwgr ftruncate"
sed -i 's/-o prog prog.o/-s -o prog prog.o/' "$T/recipes/cptstrip/src/configure"
refused cptstrip "strips before the stage" "a program stripped before it can be read"
recipe cptstage "pwgr ftruncate"
sed -i "s|^}|	mkdir -p \"\$DEST/opt/amix/doc/cptstage\"; echo x > \"\$DEST/opt/amix/doc/cptstage/COMPAT-NOTICES\"\n}|" "$T/recipes/cptstage/build.sh"
refused cptstage "which the driver writes" "a stage hook that writes the notices"
recipe cptbad "nosuchcall"
refused cptbad "no call nosuchcall in build/pkg/common/compat" "a call that is no member"

echo "compat-selftest: PASS ($n checks)"
