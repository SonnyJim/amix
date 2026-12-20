/*
 * zz9kbus.c -- the registry between ZZ9000-family board drivers and zz9ksvc
 * (include/sys/zz9kbus.h has the interface).  A misc module of a few hundred bytes:
 * board drivers and zz9ksvc name it in depend=, so the core loads it before them.
 *
 * Copyright (c) 2026 Jussi Alanärä.  MIT licence, see kernel/modules/LICENSE in the amix repository.
 *
 * Everything runs in process context (a board driver's _load and _unload, zz9ksvc's
 * _load, open and _unload), never at interrupt level, so the table needs no spl.
 *
 * _load keeps the module only where a board it serves can be: one in the AutoConfig
 * list (the Z3660's zorro:144b:01, a ZZ9000's 6d6e:03 or 6d6e:04), else the Z3660's
 * fixed window 0x10000000 past the gate of z3660gate.c (the same text as in z3660scsi
 * and z3660eth: no write; the machine identified as an A3000 or A4000, no memory, no
 * other board, no bus error and no mirror of memory there), always in full: the module
 * declares no parameter (ZFW_NOPARAM; z3660gate.c says why).  The registry itself
 * touches no board.
 */
#include <sys/types.h>
#include <sys/param.h>
#include <sys/errno.h>
#include <sys/moddefs.h>
#include <sys/zz9kbus.h>

extern int autocon();		/* (pc, index, &base, &size): 1 = listed */
#ifndef ZFW_HOOKS
extern int printf();
#endif

#ifdef __STDC__
#define ZFW(n)	zz9kbus_fixed_ ## n
#else			/* the kernel build's -traditional cpp */
#define ZFW(n)	zz9kbus_fixed_/**/n
#endif
#define ZFW_TAG	"zz9kbus"
#define ZFW_NOPARAM	/* no `fixed` parameter: the manifest's param records (z3660gate.c) */
#include "z3660gate.c"

#define ZZ9KBUS_FIXED	0x10000000UL	/* the Z3660's window without AutoConfig */
#define ZZ9KBUS_SPAN	0x08000000UL	/* all 128 MB of it */

static struct zz9kbus_board *zz9kbus_tab[ZZ9KBUS_NUNIT];

int
zz9kbus_register(bp)
struct zz9kbus_board *bp;
{
	int u;

	if (bp == 0 || bp->zb_version != ZZ9KBUS_VERSION || bp->zb_bread == 0 ||
	    bp->zb_doorbell == 0 || bp->zb_heapphys == 0 || bp->zb_bsize <= 0)
		return EINVAL;
	for (u = 0; u < ZZ9KBUS_NUNIT; u++)
		if (zz9kbus_tab[u] == bp)
			return EBUSY;
	for (u = 0; u < ZZ9KBUS_NUNIT; u++)
		if (zz9kbus_tab[u] == 0) {
			bp->zb_unit = u;
			bp->zb_hold = 0;
			zz9kbus_tab[u] = bp;
			return 0;
		}
	return ENOSPC;
}

int
zz9kbus_unregister(bp)
struct zz9kbus_board *bp;
{
	int u;

	for (u = 0; u < ZZ9KBUS_NUNIT; u++)
		if (zz9kbus_tab[u] == bp && bp != 0) {
			if (bp->zb_hold > 0)
				return EBUSY;
			zz9kbus_tab[u] = 0;
			bp->zb_unit = -1;
			return 0;
		}
	return EINVAL;
}

struct zz9kbus_board *
zz9kbus_get(unit)
int unit;
{
	struct zz9kbus_board *bp;

	if (unit < 0 || unit >= ZZ9KBUS_NUNIT || (bp = zz9kbus_tab[unit]) == 0)
		return 0;
	bp->zb_hold++;
	return bp;
}

void
zz9kbus_put(bp)
struct zz9kbus_board *bp;
{
	if (bp != 0 && bp->zb_hold > 0)
		bp->zb_hold--;
}

static int
zz9kbus_load(params)
char *params;
{
	long b, n;

	if (autocon(0x144B0001, 0, &b, &n) || autocon(0x6D6E0003, 0, &b, &n) ||
	    autocon(0x6D6E0004, 0, &b, &n))
		return 0;
	return zz9kbus_fixed_gate(ZZ9KBUS_FIXED, ZZ9KBUS_SPAN);
}

/* unload=never: board drivers keep pointers into the table's boards */
static int
zz9kbus_unload()
{
	int u;

	for (u = 0; u < ZZ9KBUS_NUNIT; u++)
		if (zz9kbus_tab[u] != 0)
			return EBUSY;
	return 0;
}

MOD_MISC_WRAPPER(zz9kbus, zz9kbus_load, zz9kbus_unload, "ZZ9000-family board registry");
