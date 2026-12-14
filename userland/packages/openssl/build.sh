# build.sh -- OpenSSL 1.1.1w hooks for build/pkg/pkgbuild.sh.
AMIX_LL_PRINTF_REVIEWED="OpenSSL %lld and %ju conversions use BIO_printf/BIO_vprintf and its internal _dopr formatter. The vsprintf import comes from native syslog: OpenSSL syslog call sites use ordinary %s, %.*s, %ld and %d formats or preformatted vsnprintf strings; the inspected libsocket format strings use %s, %d and %x."
ASM_REVIEWED="OpenSSL is currently built with no-asm, consequently none of the asm files are used."

# Preserve the same build settings for installation targets.
OPENSSL_CFLAGS=
OPENSSL_EX_LIBS=
OPENSSL_PKGCONFIG_EX_LIBS=

openssl_make() {
    make CC="$CC" AR="$AR" RANLIB="$RANLIB" \
        CFLAGS="$OPENSSL_CFLAGS" \
        EX_LIBS="$OPENSSL_EX_LIBS" \
        LIB_PKGCONFIG_EX_LIBS="$OPENSSL_PKGCONFIG_EX_LIBS" \
        "$@"
}

# Run a Make target with a separate diagnostic log.
openssl_logged_make() {
    _openssl_log=$1
    shift

    if openssl_make "$@" > "$BUILD/$_openssl_log" 2>&1; then
        return 0
    fi

    echo "[FAIL] OpenSSL make target failed: $*" >&2
    echo "       See $BUILD/$_openssl_log" >&2
    tail -35 "$BUILD/$_openssl_log" >&2
    return 1
}

build() {
    # OpenSSL uses its own Perl Configure script, not Autoconf.
    CC="$CC" AR="$AR" RANLIB="$RANLIB" \
        ./Configure gcc \
        --prefix="$PREFIX" \
        --openssldir="$PREFIX/ssl" \
        --libdir=lib \
        -lsocket \
        -lnsl \
        no-shared \
        no-asm \
        no-threads \
        no-dso \
        no-engine \
        > "$BUILD/configure.log" 2>&1 || {
            echo "[FAIL] OpenSSL Configure failed; see $BUILD/configure.log" >&2
            tail -25 "$BUILD/configure.log" >&2
            return 1
        }

    echo "  OpenSSL configured: no-shared, no-asm, no-threads"

    # AMIX compiler and package flags.
    OPENSSL_CFLAGS="$AMIX_CFLAGS $EXTRA_CFLAGS $MAKE_CFLAGS"

    # GCC14 compatibility declarations.
    OPENSSL_CFLAGS="$OPENSSL_CFLAGS -include $AMIX_GCC14_DECLS"

    # Common/package compatibility headers.
    OPENSSL_CFLAGS="$OPENSSL_CFLAGS${AMIX_COMPAT_CPPFLAGS:+ $AMIX_COMPAT_CPPFLAGS}"

    # Capture the normal OpenSSL link libraries from Configure.
    # Keep package-local compatibility libraries out of .pc metadata.
    OPENSSL_PKGCONFIG_EX_LIBS=$(sed -n \
        's/^EX_LIBS[[:space:]]*=[[:space:]]*//p' Makefile)

    [ -n "$OPENSSL_PKGCONFIG_EX_LIBS" ] || {
        echo "[FAIL] Could not read EX_LIBS from generated Makefile" >&2
        return 1
    }

    OPENSSL_EX_LIBS="$OPENSSL_PKGCONFIG_EX_LIBS"

    if [ -n "$AMIX_COMPAT_LIB" ]; then
        OPENSSL_EX_LIBS="$OPENSSL_EX_LIBS $AMIX_COMPAT_LIB"
    fi

    echo "  OpenSSL link libraries: $OPENSSL_EX_LIBS"
    echo "  OpenSSL pkg-config libraries: $OPENSSL_PKGCONFIG_EX_LIBS"

    # Build only the static libraries and OpenSSL command.
    # Do not use build_programs or the general install target:
    # those pull in unwanted fuzz-program builds.
    openssl_logged_make make.log build_libs apps/openssl || return 1
}

post_build() {
    [ -s libcrypto.a ] || {
        echo "[FAIL] libcrypto.a not built" >&2
        return 1
    }

    [ -s libssl.a ] || {
        echo "[FAIL] libssl.a not built" >&2
        return 1
    }

    [ -s apps/openssl ] || {
        echo "[FAIL] apps/openssl not built" >&2
        return 1
    }

    echo "  libcrypto.a, libssl.a and apps/openssl built"
}

stage() {
    # Install development files for dependent packages.
    # This does not invoke OpenSSL's full runtime-program build.
    openssl_logged_make install-dev.log \
        install_dev DESTDIR="$DEST" || return 1

    # Generate OpenSSL's auxiliary Perl scripts for dependent builds.
    openssl_logged_make ssl-scripts.log apps/CA.pl apps/tsget.pl || return 1

    [ -s apps/CA.pl ] && [ -s apps/tsget.pl ] || {
        echo "[FAIL] OpenSSL auxiliary scripts were not generated" >&2
        return 1
    }

    # Export build-only copies outside DEST. They must not enter the
    # installed package because Perl is not available on AMIX.
    # Dependent builds can find them under:
    # $AMIX_BUILD_ROOT/openssl/build-tools/
    OPENSSL_BUILD_TOOLS="$BUILD/build-tools"
    mkdir -p "$OPENSSL_BUILD_TOOLS" || return 1
    cp apps/CA.pl "$OPENSSL_BUILD_TOOLS/CA.pl" || return 1
    cp apps/tsget.pl "$OPENSSL_BUILD_TOOLS/tsget.pl" || return 1
    chmod 0644 "$OPENSSL_BUILD_TOOLS/CA.pl" \
        "$OPENSSL_BUILD_TOOLS/tsget.pl" || return 1

    echo "  OpenSSL build scripts exported: $OPENSSL_BUILD_TOOLS"

    # Install OpenSSL's normal runtime configuration and directories.
    openssl_logged_make install-ssldirs.log \
        install_ssldirs DESTDIR="$DEST" || return 1

    # OpenSSL's install target puts its auxiliary Perl scripts in misc.
    # Remove those runtime copies; build-only copies are exported above.
    rm -rf "$DEST$PREFIX/ssl/misc" || {
        echo "[FAIL] Could not remove staged OpenSSL ssl/misc directory" >&2
        return 1
    }

    [ -s apps/openssl ] || {
        echo "[FAIL] apps/openssl missing" >&2
        return 1
    }

    # Runtime executable.
    mkdir -p "$DEST$PREFIX/bin" || return 1
    cp apps/openssl "$DEST$PREFIX/bin/openssl" || return 1
    chmod 0755 "$DEST$PREFIX/bin/openssl" || return 1

    # Private key directory permissions.
    chmod 0700 "$DEST$PREFIX/ssl/private" || return 1

    # Install the OpenSSL command manual page.
    . "$HERE/../tools/manpages.sh" || return 1

    command -v pod2man >/dev/null 2>&1 || {
        echo "[FAIL] pod2man is required to generate OpenSSL manuals" >&2
        return 1
    }

    pod2man --name=OPENSSL --section=1 --center=OpenSSL \
        --release=1.1.1w doc/man1/openssl.pod \
        > "$BUILD/openssl.1" || return 1

    [ -s "$BUILD/openssl.1" ] || {
        echo "[FAIL] openssl(1) manual generation failed" >&2
        return 1
    }

    grep -qi "Copyright" "$BUILD/openssl.1" || {
        echo "[FAIL] Copyright section missing from openssl(1)" >&2
        return 1
    }

    grep -qi "OpenSSL Project" "$BUILD/openssl.1" || {
        echo "[FAIL] OpenSSL Project attribution missing from openssl(1)" >&2
        return 1
    }

    amix_man "$BUILD/openssl.1" 1 openssl || return 1
    amix_man_whatis || return 1

    # Package documentation.
    mkdir -p "$DEST$PREFIX/doc/openssl" || return 1

    # Verify the upstream OpenSSL 1.1.1w dual licence is complete.
    [ -s LICENSE ] || {
        echo "[FAIL] OpenSSL LICENSE is missing or empty" >&2
        return 1
    }

    for notice in \
        "OpenSSL License" \
        "Original SSLeay License" \
        "The OpenSSL Project" \
        "Eric Young" \
        "Tim Hudson" \
        "Redistribution and use in source and binary forms" \
        "THIS SOFTWARE IS PROVIDED"
    do
        grep -qi "$notice" LICENSE || {
            echo "[FAIL] OpenSSL LICENSE is missing required notice: $notice" >&2
            return 1
        }
    done

    cp LICENSE "$DEST$PREFIX/doc/openssl/LICENSE" || return 1
    chmod 0644 "$DEST$PREFIX/doc/openssl/LICENSE" || return 1

    if [ -f COMPAT-NOTICES ]; then
        cp COMPAT-NOTICES "$DEST$PREFIX/doc/openssl/COMPAT-NOTICES" || return 1
        chmod 0644 "$DEST$PREFIX/doc/openssl/COMPAT-NOTICES" || return 1
    fi
}
