/* Windows port: cast receiver pending Winsock implementation.
 * Not a fake listener: explicitly report unavailable until ported. */
#include "core/cast.h"
int cast_start(const CastHooks *h) { (void)h; return 0; }
void cast_error(const char *msg,const char *code,const char *id,int back) {
  (void)msg;(void)code;(void)id;(void)back;
}
void cast_tick(void) {}
int cast_phones(void) { return 0; }
void cast_stop(void) {}
