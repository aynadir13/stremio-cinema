/* Minimal POSIX time adapters for MinGW-w64. Native Windows runtime, no Cygwin. */
#ifndef STREMIO_CINEMA_WINDOWS_COMPAT_H
#define STREMIO_CINEMA_WINDOWS_COMPAT_H
#ifdef _WIN32
#include <time.h>
#include <string.h>
#include <strings.h>
#include <stdint.h>
static inline char *sc_strcasestr(const char *haystack,const char *needle) {
  size_t n=strlen(needle);
  if (!n) return (char *)haystack;
  for (const char *p=haystack;*p;++p)
    if (!strncasecmp(p,needle,n)) return (char *)p;
  return NULL;
}
static inline void *sc_memmem(const void *hay,size_t hn,const void *needle,size_t nn) {
  const unsigned char *h=hay,*n=needle;
  if (!nn) return (void *)hay;
  if (nn>hn) return NULL;
  for (size_t i=0;i<=hn-nn;i++) if (!memcmp(h+i,n,nn)) return (void *)(h+i);
  return NULL;
}
#define strcasestr sc_strcasestr
#define memmem sc_memmem
#define timegm _mkgmtime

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
