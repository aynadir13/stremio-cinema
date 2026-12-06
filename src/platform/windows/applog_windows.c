/* Native Windows logging backend. Preserves application output without POSIX poll/sigaction. */
#include "core/applog.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
static char file_path[MAX_PATH];
void applog_start(const char *data_dir) {
  snprintf(file_path, sizeof file_path, "%s\\applog.log", data_dir ? data_dir : ".");
  /* Leave stderr connected to the parent console/debugger, never hide startup errors. */
}
char *applog_bundle(void) {
  FILE *f = fopen(file_path, "rb");
  if (!f) { char *s = malloc(48); if(s) strcpy(s, "Windows native build: no app log available.\n"); return s; }
  fseek(f, 0, SEEK_END);
  long len = ftell(f); if (len < 0) len = 0;
  if (len > 400 * 1024) len = 400 * 1024;
  fseek(f, -len, SEEK_END);
  char *out = malloc((size_t)len + 1);
  if (!out) { fclose(f); return NULL; }
  size_t n = fread(out, 1, (size_t)len, f); out[n] = 0; fclose(f);
  return out;
}
int applog_share_start(void) { return 0; } /* log sharing port pending */
int applog_share_state(char *out, size_t cap) {
  if (out && cap) snprintf(out, cap, "unavailable");
  return -1;
}
