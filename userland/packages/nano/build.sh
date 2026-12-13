
# build.sh -- GNU nano 9.3 hooks for build/pkg/pkgbuild.sh.

configure_args() {
	echo --disable-threads
}

pre_configure() {
    export SHELL=/bin/sh
    export gl_cv_cc_wallow=none
    export gl_cv_func_fnmatch_posix=yes

    NC="$AMIX_BUILD_ROOT/ncurses/dest$PREFIX"
    ZLIB="$AMIX_BUILD_ROOT/zlib/dest$PREFIX"

    [ -f "$NC/include/ncurses/ncurses.h" ] || {
        echo "[FAIL] ncurses headers missing from $NC" >&2
        exit 1
    }
    [ -f "$NC/lib/libncurses.a" ] || {
        echo "[FAIL] libncurses.a missing from $NC" >&2
        exit 1
    }

    [ -f "$ZLIB/include/zlib.h" ] || {
        echo "[FAIL] zlib headers missing from $ZLIB" >&2
        exit 1
    }
    [ -f "$ZLIB/lib/libz.a" ] || {
        echo "[FAIL] libz.a missing from $ZLIB" >&2
        exit 1
    }

    echo "  Regenerating configure"
    autoconf -f || {
        echo "[FAIL] autoconf failed" >&2
        exit 1
    }

    if grep -q 'PKG_CHECK_MODULES(NCURSESW' configure; then
        echo "[FAIL] NCURSESW pkg-config macro remains unexpanded" >&2
        exit 1
    fi

    export CPPFLAGS="-I$NC/include/ncurses -I$NC/include -I$ZLIB/include"
    export LDFLAGS="-L$NC/lib -L$ZLIB/lib"
    export LIBS="-lnsl -lmail -L/usr/ccs/lib -lgen -lz"
}

post_configure() {
	echo "  Configure completed for AMIX using ncurses"
	echo "  Threads disabled"
}

post_build() {
	[ -f src/nano ] || {
		echo "[FAIL] nano binary not built" >&2
		exit 1
	}

	echo "  nano: $(file src/nano)"
}

stage() {
	mkdir -p \
		"$DEST$PREFIX/bin" \
		"$DEST$PREFIX/man/man1" \
		"$DEST$PREFIX/doc/nano"

	cp src/nano "$DEST$PREFIX/bin/nano"
	cp doc/nano.1 "$DEST$PREFIX/man/man1/nano.1"

	for f in COPYING NEWS README AUTHORS; do
		[ ! -f "$f" ] || cp "$f" "$DEST$PREFIX/doc/nano/"
	done

	chmod 0755 "$DEST$PREFIX/bin/nano"
	chmod 0644 "$DEST$PREFIX/man/man1/nano.1"
	chmod 0644 "$DEST$PREFIX/doc/nano"/*

	. "$HERE/../tools/manpages.sh"
	amix_man_relayout
	amix_man_whatis
}
