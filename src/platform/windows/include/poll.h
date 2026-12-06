#ifndef SC_WIN_POLL_H
#define SC_WIN_POLL_H
#include <winsock2.h>
#include <ws2tcpip.h>
#define pollfd WSAPOLLFD
#define poll(fds,count,timeout) WSAPoll((WSAPOLLFD*)(fds),(ULONG)(count),(INT)(timeout))
#ifndef POLLIN
#define POLLIN POLLRDNORM
#endif
#endif
