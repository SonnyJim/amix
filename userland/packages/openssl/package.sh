
# package.sh -- OpenSSL 1.1.1w

NAME=openssl
PKG=openssl
VERSION=1.1.1w
PKGREV=1
SOURCE_EPOCH=1694444803

SUMMARY="OpenSSL cryptography and TLS toolkit"
DESC="OpenSSL is a toolkit for TLS, cryptography, and general-purpose cryptographic functions."
CATEGORY=system
SET=base
LICENSE=OpenSSL

URL=https://github.com/openssl/openssl/releases/download/OpenSSL_1_1_1w/openssl-1.1.1w.tar.gz
SHA256=cf3098950cb4d853ad95c0841f1f9c6d3dc102dccfcacd521d93925208b76ac8

STYLE=hooks
TOOLCHAIN=gcc14
PREFIX=/opt/amix
DEPENDS=""
BUILD_DEPENDS=""

COMPAT="printf strtoimax strtoumax"
