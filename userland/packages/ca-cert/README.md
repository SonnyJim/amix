# ca-cert

Installs Certifi's Mozilla CA certificate bundle for applications using OpenSSL
on Amiga UNIX (AMIX). This is a data-only package: it installs no executables
or libraries and requires no Python runtime on the target system.

## Version

Certifi 2026.11.20. The source is the upstream Certifi release archive from
PyPI, pinned by URL and SHA-256 in `package.sh`. Certifi maintains a curated
Mozilla CA certificate bundle; using its release archive lets this package
ship that bundle without depending on Python at runtime.

Maintainer: AMIX package maintainers.

## Patches

None. The upstream certificate bundle and licence are used unchanged.

## Build notes

This package has `TOOLCHAIN=none` because it contains data, not compiled code.

The build checks that `certifi/cacert.pem` and the upstream `LICENSE` are
present and non-empty, and counts the PEM certificate entries.

Staging installs:

- `certifi/cacert.pem` as `/opt/amix/ssl/cert.pem`;
- the upstream licence as `/opt/amix/doc/ca-cert/LICENSE`.

The certificate path matches the OpenSSL 1.1.1w package's configured
`OPENSSLDIR` (`/opt/amix/ssl`), and is the default CA file location for that
OpenSSL build.

## Linkage

There are no executables, shared libraries or runtime dependencies. Applications
must use OpenSSL's default verification paths, or explicitly load
`/opt/amix/ssl/cert.pem`, to use this bundle.

Installing this package does not automatically change the CA configuration
of applications that use a different TLS implementation or a separately
configured CA file.

## Limits

The bundle is an upstream snapshot. It is not updated automatically; updates
require packaging a newer Certifi release.

Locally trusted or private certificate authorities are not added to this
upstream bundle. Administrators needing additional trust roots should configure
their applications to use an appropriate additional CA file or bundle.

## Licence

Certifi is distributed under the Mozilla Public License 2.0 (MPL-2.0).
The upstream licence text is installed at `/opt/amix/doc/ca-cert/LICENSE`.

## Test result

Built with `make recipes/ca-cert SYSTEM=../amix-system/`; package staging
and prototype checks passed. On AMIX, `pkgadd`, `pkgchk ca-cert` and the
on-box smoke test passed (113 PEM certificate entries). OpenSSL-backed Wget
successfully retrieved `https://example.com/` and correctly rejected the
self-signed certificate at `https://self-signed.badssl.com/` (exit status 5).
`pkgrm ca-cert` succeeded and removed both installed files and the package
registration.
