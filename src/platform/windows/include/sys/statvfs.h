/* Minimal real Windows volume statistics for POSIX statvfs consumers. */
#ifndef SC_WIN_STATVFS_H
#define SC_WIN_STATVFS_H
#include <windows.h>
#include <stdint.h>
struct statvfs { unsigned long f_bsize, f_frsize; uint64_t f_blocks, f_bfree, f_bavail; };
static inline int statvfs(const char *path,struct statvfs *out) {
  ULARGE_INTEGER avail,total,freeb;
  if (!GetDiskFreeSpaceExA(path,&avail,&total,&freeb)) return -1;
  out->f_bsize=4096; out->f_frsize=4096;
  out->f_blocks=total.QuadPart/4096; out->f_bfree=freeb.QuadPart/4096;
  out->f_bavail=avail.QuadPart/4096; return 0;
}
#endif
