# olha 0.4.4 for AMIX

`olha` is an LHA archiver and extractor. This AMIX port installs the
upstream Unix command-line program as `/opt/amix/bin/olha`, with an
`lha` command alias for compatibility. It adds support for creating,
listing, testing, updating, deleting and extracting LHA archives on
AMIX.

Maintainer: SonnyJim.

## Version and source

Upstream: https://codeberg.org/MastaTabs/olha

Version: 0.4.4.

Pinned source commit:

`bb13fd2c0659a5ec4ce18932ffbf8c27f387dc4d`

Source archive:

`https://codeberg.org/MastaTabs/olha/archive/bb13fd2c0659a5ec4ce18932ffbf8c27f387dc4d.tar.gz`

Source archive SHA256:

`7f3404e03effa739062bd19ff7c1eb994b9a6d7456f8442fc708ab00d4f6cf42`

The source is fetched from the pinned archive and verified against its
SHA256 before it is unpacked. Upstream source is not vendored in this
repository.

## Patches

- `0001-amix-port-correctness.patch` uses a temporary stream for the
  uncompressed fallback instead of relying on `ftruncate()`, checks
  archive seek failures while copying members, and prevents deletion
  from overwriting the original archive when the rewrite fails.

The patch is applied to a fresh temporary upstream source tree during
the build.

## Build notes

- Build the Unix command-line target only. The AmigaOS Hunk executable
  and SFX stub are not built.
- The package has one variant; it does not provide a shared-library
  variant.
- GCC 14 uses its default `gnu17` language mode. The recipe does not
  force strict C99 or ANSI mode, which would hide normal POSIX
  declarations.
- Compilation uses `-Wall -Wextra -Werror`.
- The package uses the AMIX GCC 14 cross-toolchain and its normal
  alignment flags. No imported `.s` or `.S` assembly sources are
  present in the pinned checkout.
- No `COMPAT` implementations are required.

## Linkage and installed files

The executable has no external library or runtime package dependencies.

The package installs:

- `/opt/amix/bin/olha` — main executable.
- `/opt/amix/bin/lha` — absolute symbolic link to `olha`.
- `/opt/amix/man/1/olha` — main manual page.
- `/opt/amix/man/1/lha` — manual-page alias containing an absolute
  `.so` redirect to the `olha(1)` page.
- `/opt/amix/man/whatis.d/olha` — entries for both command names.
- `/opt/amix/doc/olha/LICENSE` — upstream licence text.
- `/opt/amix/doc/olha/README.md` — upstream README.

The upstream licence is GPL-2.0-or-later. The package metadata declares
that licence and ships its text with the installed documentation.

## Known limitations

Archive positions use `long` and standard `fseek()`. On 32-bit AMIX
this limits seekable archive positions to the signed 32-bit range.
Large-file support is not claimed.

## Gates and test results

### Native host tests

The native host build passed C99 compilation with
`-Wall -Wextra -Werror`.

All ten supported compression methods passed archive creation,
integrity testing, extraction and byte-comparison tests on native test
data:

- `lh0`
- `lh1`
- `lh2`
- `lh3`
- `lh4`
- `lh5`
- `lh6`
- `lh7`
- `lzs`
- `lz5`

### AMIX build

The GCC 14 AMIX package build completed successfully. The package
build checks include the m68k SVR4 ELF, undefined-symbol, alignment,
68060 instruction, FPU, printf and staged-prototype checks.

The pinned source checkout contained no imported `.s` or `.S` files.
The GCC 14 strict gate reported no `-Wno-error` flags on compile
commands.

### AMIX target smoke test

The installed package was tested on an AMIX target. The on-box smoke
test checked the version, `lha` executable alias, `man lha` redirect,
`whatis` entries, installed licence text and archive operations.

Result:

- 13 checks passed.
- 0 checks failed.
- 0 checks skipped.

The checks covered archive creation, listing, integrity testing,
full-path and flat extraction with byte comparisons, adding a member,
replacing an existing member and deleting a selected member while
retaining the other member.

Final result:

`RES smoke PASS`

### Repository host tests

The repository's `make -C build test` suite passed. This included the
package metadata, package build, compatibility, gate-message,
man-page and packaging-tool tests.

The package metadata check also passed:

`python3 -I build/pkg/pkgmeta check userland/packages/olha`
