# package.sh -- thttpd 2.29; assignments only.
NAME=thttpd
PKG=thttpd
VERSION=2.29
PKGREV=1
SOURCE_EPOCH=1527438412

SUMMARY="thttpd lightweight HTTP server"
DESC="thttpd is a small, portable, fast HTTP server designed for Unix systems."
CATEGORY=network
SET=extra
# thttpd itself; MIT: the example stats.cgi and the package's own files
LICENSE="BSD-2-Clause AND MIT"

URL=https://acme.com/software/thttpd/thttpd-2.29.tar.gz
SHA256=99c09f47da326b1e7b5295c45549d2b65534dce27c44812cf7eef1441681a397

STYLE=configure
TOOLCHAIN=gcc14
PREFIX=/opt/amix
INSTALL_SCRIPTS="postinstall preremove"

DEPENDS=""
BUILD_DEPENDS=""
COMPAT="printf"

PATCH_STRIP=1
