/* Windows loader equivalent for Origin's POSIX dynamic library calls. */
#ifndef SC_WINDOWS_DLFCN_H
#define SC_WINDOWS_DLFCN_H
#include <windows.h>
#include <stdio.h>
#define RTLD_NOW 2
#define RTLD_LAZY 1
#define RTLD_LOCAL 0
#define RTLD_GLOBAL 0
static inline void *dlopen(const char *file, int flags) {
  (void)flags; return (void *)(file ? LoadLibraryA(file) : GetModuleHandleA(NULL));
}
static inline void *dlsym(void *handle, const char *name) {
  return handle ? (void *)GetProcAddress((HMODULE)handle,name) : NULL;
}
static inline int dlclose(void *handle) { return handle && FreeLibrary((HMODULE)handle) ? 0 : -1; }
static inline const char *dlerror(void) {
  static char err[100];
  snprintf(err,sizeof err,"Windows loader error %lu",(unsigned long)GetLastError());
  return err;
}
#endif
