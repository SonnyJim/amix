# xmine 1.0.3-Xaw

X11 Minesweeper game for AMIX, using the X Consortium Athena Widget Set
(Xaw) and the bundled Free Widget Foundation Canvas widget.

## Upstream source

- Version: 1.0.3-Xaw
- URL: http://distcache.freebsd.org/local-distfiles/joerg/xmine-1.0.3-Xaw.tar.gz
- SHA256: `6b2d3db4875d6b350f5d03e7d5d0379fc38e5f7ab6898152d0d7fc77b1b01f1f`

The build uses a fresh extraction of the verified upstream archive. No
upstream source modifications or patches are required.

## Package layout

Installs under `/opt/amix/X11R6`:

- `bin/xmine`
- `lib/X11/app-defaults/Xmine`
- `doc/xmine/` — upstream documentation and copyright notices
- `doc/xmine/source/` — complete original source archive
- `doc/xmine/source/relink/` — target object files and relinking instructions
- `/opt/amix/man/1/xmine`

The package builds both static and shared X11 variants.

## Dependencies

The application uses:

- Xaw
- Xt
- Xmu
- Xext
- X11
- SM
- ICE

The shared variant links against X11R6.3 shared client libraries and
uses `/opt/amix/X11R6/lib` as its runtime RPATH. It also supplies its
own `_XtInherit` symbol using X11R6.3's `libXtInherit.a`.

Xpm is not required. The application uses X bitmap resources (`.xbm`).

The upstream generated FreeBSD/XFree86 Makefile is not used. The package
compiles `Canvas.c` and `xmine.c` directly with the AMIX GCC14 toolchain.

## Display behaviour

The application checks the X screen plane count and selects its
monochrome or colour presentation accordingly. It does not require Xpm
or Xaw3d; the standard Xaw library is sufficient.

## Licensing

The xmine application source contains Paul Falstad's copyright notice
and Joerg Wunsch's four-clause BSD-style redistribution terms. The
required acknowledgement is:

> This product includes software developed by Paul Falstad and Joerg Wunsch.

The bundled Canvas widget by Robert H. Forsman Jr. is licensed under
the GNU Library General Public License, version 2 or (at your option)
any later version.

The package declares:

`BSD-4-Clause AND LGPL-2.0-or-later`

The installed documentation retains the component notices, the generated
SPDX licence text and the X11R6.3 notices.

Because Canvas is compiled into the executable, the package also includes
the complete upstream source archive and the target `Canvas.o` and
`xmine.o` files, with instructions for relinking against a modified
Canvas widget. These files are installed under:

`/opt/amix/X11R6/doc/xmine/source/`

The four-clause BSD acknowledgement condition applies to advertising
materials mentioning features or use of this software.

The complete GNU Library General Public License version 2 text is
installed as `doc/xmine/LGPL-2.0-or-later.txt`. The package retains the
original application and Canvas component notices separately.
