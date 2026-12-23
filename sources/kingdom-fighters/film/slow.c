/* A clock that runs SLOW times as fast (SLOW=0.1), for cubiq itself only: the graphics driver keeps the true one,
   and so does the date (0): the engine keeps a rig in memory only once its file is two seconds old.
   cc -shared -fPIC -O2 -o slow.so slow.c -ldl */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>
static struct timespec t0[4];
static double k;
__attribute__((constructor)) static void start(void) {
  k = getenv("SLOW") ? atof(getenv("SLOW")) : 1;
  syscall(SYS_clock_gettime, 1, &t0[1]);  /* 3, the time a thread worked, starts at 0 */
}
int clock_gettime(clockid_t c, struct timespec *t) {
  int r = syscall(SYS_clock_gettime, c, t);
  Dl_info i;
  if (r || (c != 1 && c != 3) || !k || !dladdr(__builtin_return_address(0), &i) || !i.dli_fname || !strstr(i.dli_fname, "cubiq")) return r;
  long long d = (t->tv_sec - t0[c].tv_sec) * 1000000000LL + (t->tv_nsec - t0[c].tv_nsec);
  long long n = t0[c].tv_nsec + (long long)(d * k);
  t->tv_sec = t0[c].tv_sec + n / 1000000000LL;
  t->tv_nsec = n % 1000000000LL;
  return 0;
}
