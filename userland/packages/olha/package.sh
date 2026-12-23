# package.sh -- olha Open LHA Archiver.
NAME=olha
PKG=olha
VERSION=0.4.4
SRCDIR=olha
PKGREV=1
#SOURCE_EPOCH=1783957463

SUMMARY="Open LHA archive utility"
DESC="olha creates, lists, tests, updates, deletes and extracts LHA archives. Supports Amiga-compatible paths, metadata and common LHA compression methods."

CATEGORY=archive
SET=extra

LICENSE=GPL-2.0-or-later

URL=https://codeberg.org/MastaTabs/olha/archive/bb13fd2c0659a5ec4ce18932ffbf8c27f387dc4d.tar.gz
SHA256=7f3404e03effa739062bd19ff7c1eb994b9a6d7456f8442fc708ab00d4f6cf42

STYLE=make
TOOLCHAIN=gcc14
PREFIX=/opt/amix

DEPENDS=""
BUILD_DEPENDS=""
COMPAT=""

PATCH_STRIP=1
