/*
 * pkgsync.c - put a written file's data on the disk before it is committed.
 *
 * The engine commits what it writes by renaming a temporary over the
 * target (cppath, the contents file) or by leaving the file in place
 * (copyf, the installed pkginfo).  On the Amix ufs the rename, the create
 * and the inode with its size reach the disk at once, while the data
 * blocks are delayed writes that fsflush pushes out up to v_autoup (60) s
 * later.  A power cut in between leaves the new name, the new size and
 * blocks that were never written.  pkg_fsync() is called on the open
 * descriptor after the last write and before the close and the commit:
 * SVR4 fsync(2) returns once the data is on the disk.
 *
 * A file system that does not do fsync answers EINVAL (or ENOSYS); that is
 * not an error here -- the file is as safe as that file system makes it.
 * Any other failure (EIO, ENOSPC) is, and errno is kept for the caller.
 *
 * SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Jussi Alanärä.  A new Amix-port file, not derived from
 * the CDDL heirloom sources -- see heirloom/AMIX-PORT.md, "Licensing".
 */

#include <stdio.h>
#include <errno.h>
#include <unistd.h>
#include <fcntl.h>
#include "pkglib.h"

int
pkg_fsync(int a_fd)
{
	if (fsync(a_fd) == 0)
		return (0);
	if (errno == EINVAL
#ifdef ENOSYS
	    || errno == ENOSYS
#endif
	    )
		return (0);
	return (-1);
}

/*
 * the same for a file by name, for files another program wrote (a class
 * action script's cp): opened for writing without truncation, fsynced,
 * closed.  A file that cannot be opened (not there, a running program's
 * text) is left as it is: 0 / -1 as pkg_fsync, 1 when not opened.
 */
int
pkg_fsync_path(char *a_path)
{
	int	fd;
	int	r;
	int	lerrno;

	if ((fd = open(a_path, O_WRONLY)) < 0)
		return (1);
	r = pkg_fsync(fd);
	lerrno = errno;
	(void) close(fd);
	errno = lerrno;
	return (r);
}

/* the same for a stdio stream: its buffer first, then the descriptor */
int
pkg_fsync_fp(FILE *a_fp)
{
	if (fflush(a_fp) != 0)
		return (-1);
	return (pkg_fsync(fileno(a_fp)));
}
