/* Minimal POSIX time adapters for MinGW-w64. Native Windows runtime, no Cygwin. */
#ifndef STREMIO_CINEMA_WINDOWS_COMPAT_H
#define STREMIO_CINEMA_WINDOWS_COMPAT_H
#ifdef _WIN32
#include <time.h>
#include <stddef.h>
static inline struct tm *sc_localtime_r(const time_t *src, struct tm *dst) {
  return localtime_s(dst, src) == 0 ? dst : NULL;
}
static inline struct tm *sc_gmtime_r(const time_t *src, struct tm *dst) {
  return gmtime_s(dst, src) == 0 ? dst : NULL;
}
#define localtime_r sc_localtime_r
#define gmtime_r sc_gmtime_r
#endif
#endif
