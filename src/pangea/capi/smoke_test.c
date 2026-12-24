// Links the packed archive the way the app does, with a stock compiler, and
// proves the engine starts, listens, answers SOCKS5, stops and starts again.
// It never reaches a server: 127.0.0.1:9 is a port nobody listens on.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "pangea_naive_capi.h"

#ifdef _WIN32
#include <winsock2.h>
#include <ws2tcpip.h>
#define close closesocket
typedef SOCKET sock_t;
#else
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>
typedef int sock_t;
#endif

static const char* kConfig =
    "{\"remoteHost\":\"127.0.0.1\",\"remotePort\":9,\"username\":\"u\","
    "\"password\":\"p\",\"serverName\":\"smoke.invalid\"}";

static void fail(const char* what) {
  char* status = PangeaNaiveStatus();
  fprintf(stderr, "FAIL: %s, status %s\n", what, status ? status : "(null)");
  exit(1);
}

static int allow(int fd) {
  return fd >= 0;
}

// Reads "socksPort":N out of the status, 0 when the engine is not running.
static int socks_port(int want_running) {
  char* status = PangeaNaiveStatus();
  if (status == NULL)
    fail("no status");
  int running = strstr(status, "\"running\":true") != NULL;
  const char* port = strstr(status, "\"socksPort\":");
  int value = port ? atoi(port + strlen("\"socksPort\":")) : 0;
  free(status);
  if (running != want_running)
    fail(want_running ? "should be running" : "should have stopped");
  return value;
}

static void greet(int port) {
  struct sockaddr_in addr;
  memset(&addr, 0, sizeof(addr));
  addr.sin_family = AF_INET;
  addr.sin_port = htons((unsigned short)port);
  addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  sock_t s = socket(AF_INET, SOCK_STREAM, 0);
  if (connect(s, (struct sockaddr*)&addr, sizeof(addr)) != 0)
    fail("cannot connect to the SOCKS listener");
  char reply[2] = {0, 0};
  if (send(s, "\x05\x01\x00", 3, 0) != 3 || recv(s, reply, 2, 0) != 2 ||
      reply[0] != 5 || reply[1] != 0)
    fail("no SOCKS5 greeting");
  close(s);
}

int main(void) {
#ifdef _WIN32
  WSADATA data;
  WSAStartup(MAKEWORD(2, 2), &data);
#endif
  PangeaNaiveSetSocketProtector(allow);
  if (PangeaNaiveStart("{}") == 0)
    fail("an empty config was accepted");
  for (int round = 1; round <= 2; round++) {
    if (PangeaNaiveStart(kConfig) != 0)
      fail("start");
    int port = socks_port(1);
    if (port <= 0)
      fail("no port");
    greet(port);
    PangeaNaiveStop();
    if (socks_port(0) != 0)
      fail("the port is still set");
    printf("round %d ok, port %d\n", round, port);
  }
  return 0;
}
