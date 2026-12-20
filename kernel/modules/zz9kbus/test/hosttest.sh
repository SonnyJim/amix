#!/bin/sh
# hosttest.sh -- host test of the zz9kbus registry (include/sys/zz9kbus.h), without a box,
# its _load (a listed board, or the fixed-window gate on the model machine of
# z3660gate_model.c), and the gate itself (z3660gate_test.c, pinned in z3660gate.sha256).
# The shipped zz9kbus/src/zz9kbus.c is compiled by the host cc with stub headers for the
# kernel's sys/param.h and sys/moddefs.h; the test includes it, so it sees the table.
#
#   usage: sh zz9kbus/test/hosttest.sh        (HOSTCC overrides cc)
set -e
top=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "${tmp:?}"' EXIT
mkdir -p "$tmp/inc/sys"
: > "$tmp/inc/sys/param.h"
cat > "$tmp/inc/sys/moddefs.h" <<'H'
#define MOD_MISC_WRAPPER(p, l, u, d) \
	int (*td_load)(char *) = l; int (*td_unload)(void) = u; char *td_desc = d
H
cp "$top/zz9kbus/src/zz9kbus.c" "$top/zz9kbus/src/z3660gate.c" "$tmp/"

cat > "$tmp/t.c" <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <errno.h>
#include <sys/types.h>
#define _KERNEL
#include "z3660gate_model.h"	/* the fixed-window gate reads the model machine */
#include "zz9kbus.c"

/* the AutoConfig list: one board id the cell names, 0 = none */
static unsigned long listed;
int
autocon(long pc, int idx, long *bp, long *sp)
{
	if (listed == 0 || (unsigned long)pc != listed || idx != 0)
		return 0;
	*bp = 0x40000000L;
	*sp = 0x01000000L;
	return 1;
}

static int checks;
#define CHECK(c, ...) do { if (!(c)) { printf("FAIL %s:%d: ", __FILE__, __LINE__); \
	printf(__VA_ARGS__); printf("\n"); exit(1); } checks++; } while (0)

static unsigned rd(char *c, int o) { return 0; }
static void bell(char *c) { }
static int hp(char *c, unsigned long a, unsigned long l, unsigned long *p) { return -1; }

static void
mk(struct zz9kbus_board *b, unsigned long id)
{
	b->zb_version = ZZ9KBUS_VERSION;
	b->zb_unit = -1;
	b->zb_id = id;
	b->zb_boff = 0x400;
	b->zb_bsize = 0x20;
	b->zb_bread = (unsigned (*)())rd;
	b->zb_doorbell = (void (*)())bell;
	b->zb_heapphys = (int (*)())hp;
}

int
main(void)
{
	struct zz9kbus_board a, b, c, bad;

	static char *a4000[] = { "exec.library", "A4000 bonus" };
	static char *a1200[] = { "exec.library", "card.resource" };

	mk(&a, ZZ9KBUS_ID_Z3660); mk(&b, ZZ9KBUS_ID_ZZ9000_Z3); mk(&c, ZZ9KBUS_ID_ZZ9000_Z2);

	/* _load: a listed board keeps it with no other read; else the fixed-window gate */
	zm_reset(); zm_kick(a1200, 2);
	listed = 0x144B0001UL;
	CHECK(td_load("") == 0 && zm_rd_rom == 0 && zm_rd_vposr == 0 && zm_probe_calls == 0,
	    "the Z3660 listed (144b:01): loaded, the gate not run");
	listed = 0x6D6E0003UL;
	CHECK(td_load("") == 0 && zm_rd_rom == 0, "a ZZ9000 Z2 listed: loaded");
	listed = 0x6D6E0004UL;
	CHECK(td_load("") == 0 && zm_rd_rom == 0, "a ZZ9000 Z3 listed: loaded");
	listed = 0;
	CHECK(td_load("") == ENXIO && zz9kbus_fixed_machine == 1 && zm_probe_calls == 0 && zm_rd_win == 0,
	    "nothing listed, an A1200 Kickstart: ENXIO (machine), the window not read");
	zm_reset(); zm_kick(a4000, 2); zz9kbus_fixed_reset();
	zm_mem(0, 0x08000000UL, 0x10000000UL);
	CHECK(td_load("") == 0 && zz9kbus_fixed_ok == 1 && zm_probe_addr == 0x10002024UL,
	    "nothing listed, an A4000 with a Z3660 at the fixed window: loaded");
	zm_reset(); zm_kick(a4000, 2); zz9kbus_fixed_reset();
	zm_mem(0, 0x10000000UL, 0x18000000UL);
	CHECK(td_load("") == ENXIO && zz9kbus_fixed_ram == 1, "listed RAM in the 128 MB window: ENXIO (ram)");
	zm_reset(); zm_kick(a4000, 2); zz9kbus_fixed_reset();
	zm_board(0, 0x0202, 0x54, 0x17000000UL, 0x01000000UL);
	CHECK(td_load("") == ENXIO && zz9kbus_fixed_board == 1, "a board at 0x17000000, inside the 128 MB: ENXIO (board)");
	zm_reset(); zm_kick(a4000, 2); zz9kbus_fixed_reset();
	zm_mem(0, 0x08000000UL, 0x10000000UL);
	CHECK(td_load("fixed=-1") == 0 && zz9kbus_fixed_never == 0 && zz9kbus_fixed_ok == 1,
	    "no parameter: a fixed=-1 in the string is not read, the gate runs, loaded");
	zm_reset(); zm_kick(a1200, 2); zz9kbus_fixed_reset();
	CHECK(td_load("fixed=1") == ENXIO && zz9kbus_fixed_mode == 0 && zz9kbus_fixed_machine == 1,
	    "no parameter: a fixed=1 in the string is not read, the A1200 Kickstart refused");
	zm_reset(); zm_kick(a4000, 2);
	listed = 0x144B0001UL;
	CHECK(td_unload() == 0, "unload with no board");
	CHECK(strcmp(td_desc, "ZZ9000-family board registry") == 0, "desc");

	/* register: units in order, refusals */
	CHECK(zz9kbus_register((struct zz9kbus_board *)0) == EINVAL, "register(0)");
	bad = a; bad.zb_version = 2;
	CHECK(zz9kbus_register(&bad) == EINVAL, "a wrong version");
	bad = a; bad.zb_heapphys = 0;
	CHECK(zz9kbus_register(&bad) == EINVAL, "no zb_heapphys");
	bad = a; bad.zb_bsize = 0;
	CHECK(zz9kbus_register(&bad) == EINVAL, "no bootstrap size");
	CHECK(zz9kbus_register(&a) == 0 && a.zb_unit == 0, "first board: unit %d", a.zb_unit);
	CHECK(zz9kbus_register(&a) == EBUSY, "the same board twice");
	CHECK(zz9kbus_register(&b) == 0 && b.zb_unit == 1, "second board: unit %d", b.zb_unit);
	CHECK(zz9kbus_register(&c) == ENOSPC && c.zb_unit == -1, "third board");
	CHECK(td_unload() == EBUSY, "unload with boards registered");

	/* get / put: holds counted; units outside or empty give 0 */
	CHECK(zz9kbus_get(-1) == 0 && zz9kbus_get(ZZ9KBUS_NUNIT) == 0, "get out of range");
	CHECK(zz9kbus_get(0) == &a && a.zb_hold == 1, "get(0): hold %d", a.zb_hold);
	CHECK(zz9kbus_get(0) == &a && a.zb_hold == 2, "get(0) again: hold %d", a.zb_hold);

	/* unregister while held: EBUSY, the board stays; after the puts it goes */
	CHECK(zz9kbus_unregister(&a) == EBUSY && zz9kbus_tab[0] == &a, "unregister while held");
	zz9kbus_put(&a);
	CHECK(zz9kbus_unregister(&a) == EBUSY, "unregister with one hold left");
	zz9kbus_put(&a);
	CHECK(a.zb_hold == 0, "hold after two puts: %d", a.zb_hold);
	zz9kbus_put(&a);
	CHECK(a.zb_hold == 0, "a put without a get went below 0");
	zz9kbus_put((struct zz9kbus_board *)0);
	CHECK(zz9kbus_unregister(&a) == 0 && a.zb_unit == -1 && zz9kbus_get(0) == 0,
	    "unregister when free");
	CHECK(zz9kbus_unregister(&a) == EINVAL, "unregister twice");
	CHECK(zz9kbus_unregister(&c) == EINVAL, "unregister a board never in");

	/* the freed unit is reused, the other unit untouched */
	CHECK(zz9kbus_register(&c) == 0 && c.zb_unit == 0, "reuse of unit 0: %d", c.zb_unit);
	CHECK(zz9kbus_get(1) == &b, "unit 1 kept its board");
	zz9kbus_put(&b);
	CHECK(zz9kbus_unregister(&b) == 0 && zz9kbus_unregister(&c) == 0, "unregister both");
	CHECK(td_unload() == 0, "unload with the table empty");

	printf("hosttest: ok (%d checks)\n", checks);
	return 0;
}
C
${HOSTCC:-cc} -std=gnu89 -Wall -Wno-unused-function -I"$tmp/inc" -I"$top/include" -I"$tmp" \
	-I"$top/zz9kbus/test" -include string.h -o "$tmp/t" "$tmp/t.c" "$top/zz9kbus/test/z3660gate_model.c" \
	2> "$tmp/cc.log" || { cat "$tmp/cc.log" >&2; exit 1; }
[ ! -s "$tmp/cc.log" ] || { cat "$tmp/cc.log" >&2; echo "hosttest: compiler warnings" >&2; exit 1; }
"$tmp/t" > "$tmp/t.out" || { cat "$tmp/t.out"; exit 1; }
grep -v '^zz9kbus: fixed window' "$tmp/t.out"

# the fixed-window gate itself (the same text and test as in z3660scsi and z3660eth),
# built as zz9kbus.c includes it (ZFW_NOPARAM)
${HOSTCC:-cc} -std=gnu89 -Wall -Wno-unused-function -DZFW_NOPARAM -I"$top/zz9kbus/src" -I"$top/zz9kbus/test" \
	-o "$tmp/g" "$top/zz9kbus/test/z3660gate_test.c" "$top/zz9kbus/test/z3660gate_model.c" 2> "$tmp/cc.log" \
	|| { cat "$tmp/cc.log" >&2; exit 1; }
[ ! -s "$tmp/cc.log" ] || { cat "$tmp/cc.log" >&2; echo "hosttest: compiler warnings" >&2; exit 1; }
"$tmp/g" > "$tmp/g.out" || { grep -v '^  ok' "$tmp/g.out"; exit 1; }
tail -1 "$tmp/g.out"
sh "$top/zz9kbus/test/z3660gate-pin.sh" "$top/zz9kbus/src/z3660gate.c" "$top/zz9kbus/test/z3660gate_model.h" \
	"$top/zz9kbus/test/z3660gate_model.c" "$top/zz9kbus/test/z3660gate_test.c" "$top/zz9kbus/test/z3660gate-pin.sh"
