# GNU nano 9.3

GNU nano is a small, friendly text editor for Unix-like systems. This package ports GNU nano 9.3 to AMIX (Amiga UNIX System V).

## Package information

- **Package:** nano
- **Version:** 9.3
- **Target:** AMIX / m68k
- **Install prefix:** `/opt/amix`
- **Executable:** `/opt/amix/bin/nano`
- **Build system:** GNU Autoconf
- **Compiler:** GCC 14 cross-toolchain

## Dependencies

Build dependencies:

- `ncurses`
- `zlib`

Nano is built with ncurses support. The zlib headers and library are supplied from the AMIX build staging directory. Thread support is disabled.

## Build

From the AMIX repository root:

```sh
make recipes/nano SYSTEM=../amix-system/
```

The package is built using the project's GCC 14 cross-compilation environment.

The build regenerates `configure` using Autoconf before configuration. This allows the configure-time compatibility changes to be applied without modifying generated configure scripts directly.

## AMIX patches

The package carries six patches to address portability and compatibility issues encountered when building Nano 9.3 for AMIX.

1. **01-nano-portability.patch** — Adds AMIX-compatible implementations and declarations for missing portability functions, including `getdtablesize()`, `getprogname()` and `wmempcpy()`, and corrects assertion header handling.

2. **02-amix-ncurses-configure.patch** — Adjusts configure-time ncurses detection for AMIX, avoiding unsupported pkg-config handling and selecting the available ncurses library.

3. **03-amix-files.patch** — Fixes filesystem portability issues, including missing function declarations, timestamp structure handling and temporary-file creation.

4. **04-amix-winio-format.patch** — Corrects integer format specifiers in terminal input/output code for compatibility with AMIX formatting support.

5. **05-amix-history-nano.patch** — Fixes formatting and signal-handling portability issues in Nano's history and main program code.

6. **06-browser-snprintf.patch** — Replaces an unsafe file-size formatting call with bounded `snprintf()` formatting for compatibility with AMIX libc.

## AMIX-specific considerations

### Terminal support

Nano uses ncurses for terminal handling.

The xterm terminal type works correctly over SSH. Telnet sessions may exhibit screen-redraw problems; this is a terminal transport issue rather than a Nano-specific problem.

### 64-bit printf conversions

AMIX libc has limitations in its handling of 64-bit integer conversions through the traditional printf family.

Nano's file-size display uses `%4ju`. The package includes compatibility changes to handle formatting requirements on AMIX, including the use of `snprintf()` for file-size display.

The package is built with the AMIX compatibility library and passes the project's GCC 14 compatibility checks.

### Floating-point instructions

The resulting executable contains 68881-compatible floating-point instructions. An FPU or appropriate FPU emulation is required.

## Installation

The package installs:

- `/opt/amix/bin/nano`
- `/opt/amix/man/1/nano`
- `/opt/amix/doc/nano/`

Ensure `/opt/amix/bin` is included in `PATH`.

## Testing

The package build runs the project's normal package checks, including:

- Prototype and staged-tree comparison
- ELF format and dependency checks
- GCC 14 instruction compatibility checks
- Undefined symbol checks
- LLPRINTF compatibility checks

The resulting executable is dynamically linked against the AMIX system libraries.

## Upstream

GNU nano: https://www.nano-editor.org/

Source release: GNU nano 9.3
