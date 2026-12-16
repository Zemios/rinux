/* SPDX-License-Identifier: MPL-2.0 */
/* A bounded TCP exchange between two sockets owned by this process. */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

static void check(int condition, const char *description)
{
    if (!condition) {
        fprintf(stderr, "local IPv4 probe: %s (errno=%d)\n", description, errno);
        exit(EXIT_FAILURE);
    }
}

static void ready(int fd, short events)
{
    struct pollfd pfd = {.fd = fd, .events = events};
    int result = poll(&pfd, 1, 2000);
    if (result == 0)
        errno = ETIMEDOUT;
    check(result == 1, "socket readiness deadline");
    check(pfd.revents & (events | POLLERR | POLLHUP), "unexpected poll status");
}

static void exchange(int sender, int receiver, const char *payload)
{
    size_t size = strlen(payload);
    char received[16];
    check(size <= sizeof(received), "fixture size");
    check(send(sender, payload, size, MSG_NOSIGNAL) == (ssize_t)size, "short test write");
    for (size_t read = 0; read < size;) {
        ready(receiver, POLLIN);
        ssize_t count = recv(receiver, received + read, size - read, 0);
        check(count > 0, "test reply stopped before the end");
        read += (size_t)count;
    }
    check(memcmp(received, payload, size) == 0, "test payload differs");
}

int main(int argc, char **argv)
{
    const char *address = NULL;
    if (argc == 2 && strcmp(argv[1], "loopback") == 0)
        address = "127.0.0.1";
    if (argc == 2 && strcmp(argv[1], "before") == 0)
        address = "10.0.2.15";
    if (argc == 2 && strcmp(argv[1], "after") == 0)
        address = "10.0.2.17";
    check(address != NULL, "expected loopback, before or after");

    struct sockaddr_in local = {.sin_family = AF_INET};
    check(inet_pton(AF_INET, address, &local.sin_addr) == 1, "invalid fixture address");
    int server = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0);
    check(server >= 0, "cannot open listener");
    check(bind(server, (struct sockaddr *)&local, sizeof(local)) == 0, "cannot bind local address");
    check(listen(server, 1) == 0, "cannot listen");
    socklen_t length = sizeof(local);
    check(getsockname(server, (struct sockaddr *)&local, &length) == 0 &&
          local.sin_port != 0, "cannot obtain the test port");

    int client = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0);
    check(client >= 0, "cannot open client");
    if (connect(client, (struct sockaddr *)&local, sizeof(local)) != 0) {
        check(errno == EINPROGRESS, "cannot connect to own address");
        ready(client, POLLOUT);
        int error = 0;
        length = sizeof(error);
        check(getsockopt(client, SOL_SOCKET, SO_ERROR, &error, &length) == 0,
              "cannot read connection error");
        errno = error;
        check(error == 0, "local connection failed");
    }

    ready(server, POLLIN);
    struct sockaddr_in peer = {0};
    length = sizeof(peer);
    int accepted = accept4(server, (struct sockaddr *)&peer, &length, SOCK_NONBLOCK);
    check(accepted >= 0, "cannot accept local client");
    check(peer.sin_family == AF_INET && peer.sin_addr.s_addr == local.sin_addr.s_addr,
          "local client used a different IPv4 source");
    exchange(client, accepted, "rinux-local");
    exchange(accepted, client, "reply");
    check(close(accepted) == 0 && close(client) == 0 && close(server) == 0,
          "cannot close test sockets");
    puts("local TCP exchange complete");
    return EXIT_SUCCESS;
}
