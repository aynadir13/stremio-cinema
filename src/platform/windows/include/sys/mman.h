/* Read-only mapped font files on Win32. */
#ifndef SC_WIN_MMAN_H
#define SC_WIN_MMAN_H
#include <windows.h>
#include <io.h>
#include <stdint.h>
#include <stddef.h>
#define PROT_READ 1
#define MAP_PRIVATE 2
#define MAP_FAILED ((void *)-1)
static inline void *mmap(void *want,size_t length,int prot,int flags,int fd,long long offset) {
  (void)want;(void)prot;(void)flags;
  HANDLE file=(HANDLE)_get_osfhandle(fd);
  if(file==INVALID_HANDLE_VALUE) return MAP_FAILED;
  HANDLE map=CreateFileMappingA(file,NULL,PAGE_READONLY,0,0,NULL);
  if(!map) return MAP_FAILED;
  void *p=MapViewOfFile(map,FILE_MAP_READ,(DWORD)((uint64_t)offset>>32),(DWORD)offset,length);
  CloseHandle(map);
  return p?p:MAP_FAILED;
}
static inline int munmap(void *p,size_t length) {
  (void)length;return UnmapViewOfFile(p)?0:-1;
}
#endif
