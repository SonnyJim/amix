# thttpd 2.29

Lightweight HTTP server ported to AMIX (Amiga UNIX System V 2.1c).

## Package

- **Name:** thttpd
- **Version:** 2.29
- **Revision:** 1
- **Category:** network
- **Set:** extra
- **License:** BSD-2-Clause
- **Install prefix:** `/opt/amix`

## Features

- Small, standalone HTTP server.
- Serves static files.
- Generates directory listings when a directory has no configured index file.
- Supports HTTP range requests.
- Runs under an unprivileged account after startup.
- Can run CGI programs via /var/www/cgi-bin

## Installation layout

| Path | Purpose |
|---|---|
| `/opt/amix/sbin/thttpd` | HTTP server executable |
| `/opt/amix/man/8/thttpd` | Manual page |
| `/etc/thttpd.conf` | Server configuration |
| `/etc/init.d/thttpd` | Service control script |
| `/var/www` | Document root |
| `/var/run/thttpd.pid` | Runtime PID file |

## Configuration

The installed `/etc/thttpd.conf` contains:

```ini
# thttpd configuration
port=80
dir=/var/www
user=nobody
```

- `port=80` listens for HTTP connections on port 80.
- `dir=/var/www` sets the document root.
- `user=nobody` makes thttpd drop privileges to the existing `nobody` account.

Directory listings are generated automatically when a requested directory does not contain an index file.

Place website files under `/var/www`.

## CGI

CGI execution is restricted to `/var/www/cgi-bin` by:

```ini
cgipat=/cgi-bin/*
```

Install CGI programs in that directory. They must have executable permissions
(for example, mode `0755`) and be readable by the `nobody` account.

CGI programs execute with the server's unprivileged `nobody` identity.
Do not install CGI programs from untrusted sources.

The CGI directory is installed as `root:nobody`, mode `0755`, so the server
can execute programs there but cannot modify the directory.

## Security and permissions

The document root is installed with:

- Owner: `root`
- Group: `nobody`
- Mode: `0755`

This allows the server to read and serve files without granting it write access to the document root.

The configuration file is installed as `root:sys`, mode `0644`.

The service starts with the privileges needed to bind to port 80. thttpd then changes to the configured `nobody` account.

Do not make the document root writable by `nobody` unless a future application explicitly requires it.

## Service management

The package installs an init script at `/etc/init.d/thttpd`.

Startup links:

- `/etc/rc2.d/S78thttpd`
- `/etc/rc1.d/K38thttpd`
- `/etc/rc0.d/K38thttpd`

The service uses the AMIX `rc.subr` helpers and can be controlled with:

```sh
/etc/init.d/thttpd start
/etc/init.d/thttpd stop
/etc/init.d/thttpd restart
```

The service is enabled by default unless `/etc/rc.conf` contains:

```sh
thttpd=no
```

Other configuration can be found in /etc/thttpd.conf

## AMIX porting notes

The port includes compatibility patches for AMIX's System V environment and older libc interfaces.

Notable adaptations include:

- Syslog ABI compatibility declarations.
- Missing socket and system-call prototypes.
- `waitpid()` compatibility in place of the unavailable `wait3()` path.
- `uname()` for hostname retrieval.
- `sysconf(_SC_OPEN_MAX)` for file descriptor limits.
- AMIX-compatible handling of 32-bit `off_t` and `time_t` formatting.
- 32-bit `long` formatting for file offsets, file sizes, and transferred-byte counts.

AMIX defines `off_t` as a 32-bit `long`. The port therefore uses matching `%ld` conversions for HTTP `Content-Range` and `Content-Length` headers, directory listing sizes, and access-log byte counts. This avoids unsupported long-long format conversions.

The HTTP header formatting paths use `my_snprintf()` and `vsnprintf()`, supplied through `libamixc99`.

## Hardware requirements

The `thttpd` executable contains floating-point instructions and requires
an FPU (68881/68882, or an integrated 040/060 FPU).

The `stats.cgi` executable does not require an FPU.

## AMIX status page

The package installs a small system status dashboard at
`/var/www/index.html`. It displays system uptime, logged-in user count,
filesystem usage, and the time the response was generated.

The dashboard retrieves its data from `/cgi-bin/stats.cgi` every 10 seconds. The CGI program is built from `files/stats.c` during the package
`stage()` hook using the framework's target compiler and AMIX build flags.
It is installed as `/var/www/cgi-bin/stats.cgi`.


## Build verification

The package was successfully built with the GCC 14 AMIX cross-toolchain. The build passed the strict compiler, alignment, compatibility, prototype, ELF, undefined-symbol, dependency, FPU, 68060 instruction, long-long printf, and package datastream checks. The staged tree matched the 35 entries in the package prototype.

The build verifies cross-compilation and package structure; it does not by itself constitute an on-machine runtime test.

## Patch list

Package source patches are maintained in `patches/` and applied by the normal package build process.

| Patch | Description |
|---|---|
| `01-amix-syslog-abi.patch` | Syslog ABI compatibility |
| `02-amix-thttpd-prototypes.patch` | Missing writev prototype |
| `03-amix-waitpid.patch` | waitpid compatibility |
| `04-amix-accept-prototype.patch` | accept prototype |
| `05-amix-getsockname-prototype.patch` | getsockname prototype |
| `06-amix-socket-crypt-headers.patch` | Socket and crypt declarations |
| `07-amix-uname-hostname.patch` | Hostname retrieval using uname |
| `08-amix-fd-limit-sysconf.patch` | File descriptor limit handling |
| `09-amix-syslog-stats-format.patch` | 32-bit statistics formatting for the AMIX syslog ABI |
| `10-amix-offt-printf-format.patch` | 32-bit `off_t` and byte-count formatting in HTTP headers, directory listings, and access logs |

## Upstream

https://acme.com/software/thttpd/
