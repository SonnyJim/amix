# dopewars

**Version:** 1.4.8
**Platform:** AMIX 2.1c (m68k)
**Category:** Games
**License:** GPL-2.0-or-later
**Upstream:** https://sourceforge.net/projects/dopewars/

## Description

dopewars is a turn-based strategy game inspired by the classic Drug Wars game. Play as a dealer buying and selling drugs, managing money and avoiding law enforcement.

This port builds the curses-based terminal interface and enables networking support.

## AMIX port notes

The AMIX package includes several compatibility changes:

- Uses the ncurses library for terminal handling.
- Enables networking using the AMIX socket interface.
- Adds missing AMIX socket and `select()` function declarations.
- Replaces Unix-side uses of the non-standard `index()` function with `strchr()`.
- Stores high scores in `/var/opt/amix/dopewars.sco` by default.

The high-score location can still be overridden through the game configuration.

## Installation

The package installs the executable at:

```text
/opt/amix/bin/dopewars
```

Documentation and licence files are installed under:

```text
/opt/amix/doc/dopewars/
```

## Building

Build using the AMIX package framework from the project root:

```sh
make recipes/dopewars SYSTEM=../amix-system/
```

The package depends on the `ncurses` package.

## Running

Run from an AMIX shell:

```sh
/opt/amix/bin/dopewars
```

The game requires a compatible terminal and a working ncurses installation.

## Testing

The package includes `tests/smoke.sh` for checking the installed package on an AMIX system. Run it from the package directory:

```sh
sh tests/smoke.sh
```

The smoke test checks the installed package; it does not replace interactive gameplay or networking tests.

## Files

The high-score file `/var/opt/amix/dopewars.sco` is made empty by the
package's `postinstall` when there is none. It is not a package object:
an upgrade or a reinstall keeps the scores, and `pkgchk` does not report
them as changes. `apkg remove dopewars` leaves it; remove it by hand if you
want the scores gone. It is mode 0666, so every player's game can record a
score, and any user can also edit it.

In the recipe:

- `patches/` — AMIX compatibility and behaviour patches.
- `tests/smoke.sh` — installed-package smoke test.
- `package.sh` — package metadata and dependencies.
- `build.sh` — configure and staging hooks.
- `prototype` — installed package file manifest.
