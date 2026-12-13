# build.sh -- thttpd hooks for build/pkg/pkgbuild.sh.

# The HTTP Content-Length/Content-Range %lld formats use my_snprintf(),
# configured with HAVE_VSNPRINTF; vsnprintf is supplied by libamixc99.
# Directory-listing sizes use libamixc99 snprintf before libc fprintf.
# Statistics syslog formats use %ld because AMIX off_t/time_t are 32-bit.

post_configure() {
    THHTTPD_DEFS=$(sed -n 's/^DEFS[[:space:]]*=[[:space:]]*//p' Makefile)
    THHTTPD_INCLS=$(sed -n 's/^INCLS[[:space:]]*=[[:space:]]*//p' Makefile)
    MAKE_CFLAGS="$MAKE_CFLAGS $THHTTPD_DEFS $THHTTPD_INCLS"
}

make_args() {
    echo 'SUBDIRS='
}

stage() {
    mkdir -p "$DEST$PREFIX/sbin" "$DEST$PREFIX/man/man8"
    mkdir -p "$DEST$PREFIX/share/examples/thttpd"
    mkdir -p "$DEST/etc/init.d" "$DEST/etc/rc0.d"
    mkdir -p "$DEST/etc/rc1.d" "$DEST/etc/rc2.d"
    mkdir -p "$DEST/var/www" "$DEST/var/www/cgi-bin"

    cp thttpd "$DEST$PREFIX/sbin/thttpd"
    cp thttpd.8 "$DEST$PREFIX/man/man8/thttpd.8"
    cp "$HERE/files/thttpd.init" "$DEST/etc/init.d/thttpd"
    cp "$HERE/files/thttpd.conf" \
        "$DEST$PREFIX/share/examples/thttpd/thttpd.conf"
    cp "$HERE/files/index.html" "$DEST/var/www/index.html"

    mkdir -p "$DEST$PREFIX/doc/thttpd"
    cp "$HERE/files/LICENSE" "$DEST$PREFIX/doc/thttpd/LICENSE"
    chmod 0644 "$DEST$PREFIX/doc/thttpd/LICENSE"
    chmod 0755 "$DEST$PREFIX/sbin/thttpd"
    chmod 0644 "$DEST$PREFIX/man/man8/thttpd.8"
    chmod 0755 "$DEST/etc/init.d/thttpd"

    # Install upstream and package-authored manual pages in the AMIX layout.
    . "$HERE/../tools/manpages.sh"
    amix_man_relayout
    amix_man "$HERE/man/thttpd.conf.5" 5
    amix_man "$HERE/man/stats.cgi.8" 8
    amix_man "$HERE/man/thttpd.init.8" 8
    amix_man_whatis
    chmod 0644 "$DEST$PREFIX/share/examples/thttpd/thttpd.conf"
    chmod 0755 "$DEST/var/www" "$DEST/var/www/cgi-bin"
    chmod 0644 "$DEST/var/www/index.html"

    ln -sf /etc/init.d/thttpd "$DEST/etc/rc0.d/K38thttpd"
    ln -sf /etc/init.d/thttpd "$DEST/etc/rc1.d/K38thttpd"
    ln -sf /etc/init.d/thttpd "$DEST/etc/rc2.d/S78thttpd"

    if [ -z "$CC" ]; then
        echo "thttpd: CC is not set; cannot cross-compile stats.cgi" >&2
        return 1
    fi
    $CC $AMIX_CFLAGS $EXTRA_CFLAGS $MAKE_CFLAGS \
        -o "$DEST/var/www/cgi-bin/stats.cgi" "$HERE/files/stats.c" -lsocket -lnsl || return 1
    chmod 0755 "$DEST/var/www/cgi-bin/stats.cgi"

    echo "  thttpd staged: $DEST$PREFIX/sbin/thttpd"
}
