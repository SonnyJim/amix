# OpenSSL 1.1.1w for AMIX

OpenSSL provides cryptographic libraries, TLS functionality and a command-line utility. This package adds a GCC 14-compatible, static-only OpenSSL 1.1.1w installation under `/opt/amix`, including public development headers, libraries, pkg-config metadata, configuration files and the `openssl` command.

Maintainer: AMIX package contributors.

## Version

- **Upstream:** OpenSSL 1.1.1w
- **Source:** [Official OpenSSL GitHub release archive](https://github.com/openssl/openssl/releases/download/OpenSSL_1_1_1w/openssl-1.1.1w.tar.gz)
- **SHA256:** `cf3098950cb4d853ad95c0841f1f9c6d3dc102dccfcacd521d93925208b76ac8`
- **Licence:** OpenSSL License and Original SSLeay License.

Version 1.1.1w is the final release of the OpenSSL 1.1.1 series. The source archive is pinned by its SHA256 digest.

## Patches

Patches are applied in numeric order.

| Patch | Purpose |
|---|---|
| `01-amix-no-ipv6-apps.patch` | Guards IPv6-specific socket application code for the IPv4-only AMIX network environment. |
| `02-amix-in_addr_t-fallback.patch` | Provides an `in_addr_t` fallback for AMIX system headers. |
| `03-amix-shut-rd.patch` | Defines the missing `SHUT_RD` socket shutdown constant. |
| `04-amix-ssl-ctrl-no-jump-tables.patch` | Prevents compiler-generated jump tables in the affected SSL BIO control dispatcher on AMIX. |
| `05-amix-buildinfo.patch` | Removes transient build-container paths and AMIX build-only include options from embedded compiler information. |
| `06-amix-pkgconfig-libs.patch` | Keeps the package-local compatibility archive out of installed pkg-config metadata while retaining the required system link libraries. |

## Build notes

The package uses `STYLE=hooks` because OpenSSL uses its own Perl `Configure` system rather than Autoconf.

The build uses the AMIX GCC 14 toolchain and the following configuration:

- `no-shared`: builds static libraries only.
- `no-asm`: uses OpenSSL's C implementations rather than upstream assembly implementations.
- `no-threads`: disables OpenSSL's threading support.
- `no-dso`: disables dynamic shared-object loading.
- `no-engine`: disables engine support.

The installation prefix is `/opt/amix`, with the OpenSSL configuration directory at `/opt/amix/ssl`.

The recipe builds `libcrypto.a`, `libssl.a` and the `openssl` application without invoking the general application and fuzz-program build targets.

### AMIX compatibility

The package uses the GCC 14 declaration header and AMIX compatibility support for functions unavailable or unsuitable in the stock system libraries.

The compatibility archive is included in the OpenSSL executable link, but its build-tree path is deliberately excluded from installed pkg-config metadata.

The OpenSSL auxiliary Perl scripts `CA.pl` and `tsget.pl` are generated during staging and copied to:

`$AMIX_BUILD_ROOT/openssl/build-tools/`

These are build-time resources for dependent packages declaring `BUILD_DEPENDS="openssl"`. They are not installed into the AMIX runtime filesystem because Perl is not available on the target system.

The Perl-based `c_rehash` utility is not packaged.

### Formatting compatibility

AMIX's stock libc `printf` family does not correctly handle all 64-bit integer format conversions.

OpenSSL's `%lld` and `%ju` formatting sites use `BIO_printf()` and `BIO_vprintf()`, which use OpenSSL's internal `_dopr` formatter rather than libc's `printf` implementation.

The executable also imports `vsprintf` through the native AMIX syslog implementation. The syslog call sites use ordinary conversions, not the flagged 64-bit formats. OCSP's variable messages are preformatted using `vsnprintf`. The corresponding `libsocket` syslog formats inspected during the port use ordinary `%s`, `%d` and `%x` conversions.

This has been reviewed and documented in `AMIX_LL_PRINTF_REVIEWED` in `build.sh`, allowing the LLPRINTF gate to verify the executable without replacing native syslog.

## Linkage

The package installs:

- `libcrypto.a`
- `libssl.a`
- `openssl`

The OpenSSL libraries are static archives. The `openssl` executable is dynamically linked against the AMIX system libraries:

- `libsocket.so`
- `libnsl.so`
- `/usr/lib/libc.so.1`

The installed pkg-config files are:

- `libcrypto.pc`
- `libssl.pc`
- `openssl.pc`

The OpenSSL link configuration retains `-lsocket -lnsl` in the appropriate private library metadata. The package-local compatibility archive is not exposed to dependent packages.

Dependent packages should use the installed OpenSSL headers and libraries through the AMIX build dependency mechanism, rather than referencing paths in the OpenSSL build directory.

## Installation layout

The package installs under `/opt/amix`:

- `bin/openssl`
- `include/openssl/`
- `lib/libcrypto.a`
- `lib/libssl.a`
- `lib/pkgconfig/`
- `ssl/openssl.cnf`
- `ssl/openssl.cnf.dist`
- `ssl/ct_log_list.cnf`
- `ssl/ct_log_list.cnf.dist`
- `ssl/certs/`
- `ssl/private/`
- `man/1/openssl`
- `man/whatis.d/openssl`
- `doc/openssl/LICENSE`
- `doc/openssl/COMPAT-NOTICES`

The private-key directory is installed with mode `0700`.

The package does not install the generated Perl scripts or other miscellaneous upstream scripts into the runtime filesystem.

## Limits

- IPv6-specific socket application functionality is excluded for AMIX.
- Architecture-specific OpenSSL assembly is disabled.
- OpenSSL threading support is disabled.
- Dynamic shared-object loading and engine support are disabled.
- Only static OpenSSL libraries are installed.
- `c_rehash` is omitted because it requires Perl, which is unavailable on AMIX.
- `CA.pl` and `tsget.pl` are available to dependent package builds only; they are not runtime utilities.
- The `libcrypto.a` archive and `openssl` executable contain floating-point instructions and require an FPU. The package scan identifies no 68040/68060-only FPU instruction forms, so a 68881/68882, 68040 or 68060 FPU is sufficient.

## Gates and test result

The package build applies the AMIX package checks, including:

- GCC 14 strict compilation and implicit-declaration checks.
- Pointer/integer conversion checks.
- Alignment flag verification.
- Compatibility archive checks.
- Static archive and ELF inspection.
- Undefined symbol and runtime dependency checks.
- 68060 instruction and code-generation checks.
- FPU instruction checks.
- LLPRINTF review.
- Licence and manual-page checks.
- Prototype-to-staged-payload consistency.

The package must be rebuilt after changes to the final patch series and staging rules. The final build output and on-target installation/runtime results should be recorded here when verified.

Target-system testing has not yet been recorded.
