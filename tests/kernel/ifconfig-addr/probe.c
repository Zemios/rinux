/* SPDX-License-Identifier: MPL-2.0 */
/* Check the legacy IPv4 ioctl ABI from a disposable guest, never from the host. */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <grp.h>
#include <net/if.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

struct config {
    uint32_t address;
    uint32_t mask;
    short flags;
};

static void verify(int condition, const char *description) {
    if (!condition) {
        fprintf(stderr, "ifconfig probe: %s (errno=%d)\n", description, errno);
        exit(EXIT_FAILURE);
    }
}

static void record(const char *line) {
    size_t size = strlen(line);
    verify(write(STDOUT_FILENO, line, size) == (ssize_t)size, "could not emit full result");
}

static struct ifreq request(const char *name) {
    struct ifreq req = {0};
    verify(strlen(name) < sizeof(req.ifr_name), "interface name does not fit");
    memcpy(req.ifr_name, name, strlen(name) + 1);
    return req;
}

static uint32_t ipv4(const char *text) {
    struct in_addr addr;
    verify(inet_pton(AF_INET, text, &addr) == 1, "invalid fixture address");
    return addr.s_addr;
}

static uint32_t get_ipv4(int fd, unsigned long op, const char *name) {
    struct ifreq req = request(name);
    struct sockaddr_in addr;
    _Static_assert(sizeof(addr) == sizeof(req.ifr_addr), "unexpected IPv4 sockaddr ABI");
    verify(ioctl(fd, op, &req) == 0, "could not read IPv4 configuration");
    memcpy(&addr, &req.ifr_addr, sizeof(addr));
    verify(addr.sin_family == AF_INET, "wrong family on IPv4 readback");
    return addr.sin_addr.s_addr;
}

static void set_ipv4(int fd, unsigned long op, const char *name, const char *value, int expected) {
    struct ifreq req = request(name);
    struct sockaddr_in addr = {.sin_family = AF_INET, .sin_addr.s_addr = ipv4(value)};
    /* These IPv4 setters use the same sockaddr slot in the ifreq union. */
    memcpy(&req.ifr_addr, &addr, sizeof(addr));
    errno = 0;
    int rc = ioctl(fd, op, &req);
    if (expected) {
        verify(rc == -1 && errno == expected, "wrong rejection of IPv4 write");
    } else {
        verify(rc == 0, "IPv4 write failed");
    }
}

static short get_flags(int fd) {
    struct ifreq req = request("eth0");
    verify(ioctl(fd, SIOCGIFFLAGS, &req) == 0, "could not read link flags");
    return req.ifr_flags;
}

static void set_flags(int fd, short flags, int expected) {
    struct ifreq req = request("eth0");
    req.ifr_flags = flags;
    errno = 0;
    int rc = ioctl(fd, SIOCSIFFLAGS, &req);
    verify(expected ? rc == -1 && errno == expected : rc == 0, "unexpected link flags result");
}

static struct config snapshot(int fd, const char *address, const char *mask) {
    struct config state = {
        .address = get_ipv4(fd, SIOCGIFADDR, "eth0"),
        .mask = get_ipv4(fd, SIOCGIFNETMASK, "eth0"),
        .flags = get_flags(fd),
    };
    verify(state.address == ipv4(address), "address readback differs");
    verify(state.mask == ipv4(mask), "netmask readback differs");
    verify(state.flags & IFF_UP, "eth0 is not up");
    return state;
}

static void denied_without_capability(int fd, short flags) {
    pid_t pid = fork();
    verify(pid >= 0, "fork for unprivileged control failed");
    if (pid == 0) {
        verify(setgroups(0, NULL) == 0 && setgid(65534) == 0 && setuid(65534) == 0,
               "could not drop identity for the control");
        verify(getuid() == 65534 && geteuid() == 65534, "unexpected control identity");
        set_ipv4(fd, SIOCSIFADDR, "eth0", "10.0.2.19", EPERM);
        set_ipv4(fd, SIOCSIFNETMASK, "eth0", "255.255.255.192", EPERM);
        set_flags(fd, flags, EPERM);
        _exit(EXIT_SUCCESS);
    }
    int status;
    verify(waitpid(pid, &status, 0) == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0,
           "unprivileged configuration controls did not pass");
}

static void verify_binding(int fd) {
    // Bind to the new address, not just a status field. The initial address
    // must no longer be present in this single-CIDR interface.
    struct sockaddr_in local = {
        .sin_family = AF_INET,
        .sin_addr.s_addr = ipv4("10.0.2.15"),
    };
    errno = 0;
    verify(bind(fd, (const struct sockaddr *)&local, sizeof(local)) == -1 &&
           errno == EADDRNOTAVAIL, "previous address remained bindable");
    local.sin_addr.s_addr = ipv4("10.0.2.17");
    verify(bind(fd, (const struct sockaddr *)&local, sizeof(local)) == 0,
           "could not bind the new address");
    record("REPRO_BIND_NEW_ADDR_OK\n");
}

int main(int argc, char **argv) {
    verify(argc == 2, "expected configure or readback");
    int fd = socket(AF_INET, SOCK_DGRAM | SOCK_CLOEXEC, 0);
    verify(fd >= 0, "could not open a configuration socket");

    if (strcmp(argv[1], "configure") == 0) {
        struct config initial = snapshot(fd, "10.0.2.15", "255.255.255.0");
        record("REPRO_INITIAL_IP_OK\n");

        set_ipv4(fd, SIOCSIFADDR, "eth0", "10.0.2.18", 0);
        snapshot(fd, "10.0.2.18", "255.255.255.0");
        record("REPRO_ADDR_PRESERVES_MASK\n");

        set_ipv4(fd, SIOCSIFNETMASK, "eth0", "255.255.255.128", 0);
        struct config changed = snapshot(fd, "10.0.2.18", "255.255.255.128");
        record("REPRO_MASK_PRESERVES_ADDR\n");

        set_flags(fd, changed.flags, 0);
        set_flags(fd, changed.flags & ~IFF_UP, EOPNOTSUPP);
        verify(get_flags(fd) == initial.flags, "read-only flags changed");
        record("REPRO_FLAGS_HONEST\n");

        set_ipv4(fd, SIOCSIFADDR, "missing0", "10.0.2.19", ENODEV);
        set_ipv4(fd, SIOCSIFNETMASK, "eth0", "255.0.255.0", EINVAL);
        record("REPRO_INVALID_REJECTED\n");

        denied_without_capability(fd, changed.flags);
        record("REPRO_CAPABILITY_OK\n");
        struct config after = snapshot(fd, "10.0.2.18", "255.255.255.128");
        verify(after.flags == changed.flags, "rejected requests changed flags");
        record("REPRO_NO_MUTATION_ON_ERROR\n");
    } else if (strcmp(argv[1], "readback") == 0) {
        snapshot(fd, "10.0.2.17", "255.255.255.0");
        record("REPRO_IOCTL_READBACK_OK\n");
        verify_binding(fd);
    } else {
        verify(0, "unknown probe action");
    }
    verify(close(fd) == 0, "could not close configuration socket");
    return EXIT_SUCCESS;
}
