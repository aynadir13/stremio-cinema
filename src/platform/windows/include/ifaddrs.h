/* Native Windows adapter enumeration used by Origin local-device networking. */
#ifndef SC_WIN_IFADDRS_H
#define SC_WIN_IFADDRS_H
#include <winsock2.h>
#include <ws2tcpip.h>
#include <iphlpapi.h>
#include <stdlib.h>
#include <string.h>
#include <net/if.h>
struct ifaddrs {
  struct ifaddrs *ifa_next;
  char *ifa_name;
  unsigned ifa_flags;
  struct sockaddr *ifa_addr;
};
static inline void freeifaddrs(struct ifaddrs *list) {
  while (list) { struct ifaddrs *next = list->ifa_next;
    free(list->ifa_name); free(list->ifa_addr); free(list); list=next; }
}
static inline int getifaddrs(struct ifaddrs **out) {
  if (!out) return -1; *out=NULL;
  ULONG len=16000;
  IP_ADAPTER_ADDRESSES *adapters=malloc(len);
  if (!adapters) return -1;
  ULONG ret=GetAdaptersAddresses(AF_INET, GAA_FLAG_SKIP_ANYCAST|GAA_FLAG_SKIP_MULTICAST|GAA_FLAG_SKIP_DNS_SERVER,
      NULL,adapters,&len);
  if (ret==ERROR_BUFFER_OVERFLOW) {
    IP_ADAPTER_ADDRESSES *tmp=realloc(adapters,len);
    if (!tmp) { free(adapters); return -1; }
    adapters=tmp;
    ret=GetAdaptersAddresses(AF_INET,GAA_FLAG_SKIP_ANYCAST|GAA_FLAG_SKIP_MULTICAST|GAA_FLAG_SKIP_DNS_SERVER,NULL,adapters,&len);
  }
  if (ret!=NO_ERROR) { free(adapters); return -1; }
  struct ifaddrs **tail=out;
  for (IP_ADAPTER_ADDRESSES *a=adapters;a;a=a->Next) {
    for (IP_ADAPTER_UNICAST_ADDRESS *u=a->FirstUnicastAddress;u;u=u->Next) {
      if (!u->Address.lpSockaddr || u->Address.lpSockaddr->sa_family!=AF_INET) continue;
      struct ifaddrs *n=calloc(1,sizeof *n);
      if (!n) { freeifaddrs(*out);*out=NULL;free(adapters);return -1; }
      n->ifa_name=_strdup(a->AdapterName);
      n->ifa_addr=malloc(sizeof(struct sockaddr_in));
      if (!n->ifa_name || !n->ifa_addr) {free(n->ifa_name);free(n->ifa_addr);free(n);freeifaddrs(*out);*out=NULL;free(adapters);return -1;}
      memcpy(n->ifa_addr,u->Address.lpSockaddr,sizeof(struct sockaddr_in));
      n->ifa_flags=(a->OperStatus==IfOperStatusUp ? IFF_UP|IFF_RUNNING:0) |
                    (a->IfType==IF_TYPE_SOFTWARE_LOOPBACK ? IFF_LOOPBACK:0);
      *tail=n;tail=&n->ifa_next;
    }
  }
  free(adapters);return 0;
}
#endif
