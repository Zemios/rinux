/* x86-64 Linux ABI checks. Unlike the POSIX cases, call each number directly:
 * libc may implement e.g. stat() via newfstatat() rather than the named syscall.
 * The same static executable runs on both kernels inside a private directory. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

#include "abi.h"

#if !defined(__linux__) || !defined(__x86_64__) || defined(__ILP32__)
#error "The direct ABI probe requires Linux x86-64 LP64 headers"
#endif

void check_abi(void (*report)(const char *, int, int)) {
    char buf[64] = {0};
    struct stat st;
    long fd = syscall(SYS_openat, (long)AT_FDCWD, "abi-file", O_CREAT | O_EXCL | O_RDWR, 0600);
    long second = syscall(SYS_openat, (long)AT_FDCWD, "abi-file", O_CREAT | O_EXCL | O_RDWR, 0600);
    report("abi_openat", fd >= 0 && second == -1 && errno == EEXIST, 0);
    if (second >= 0) close((int)second);

    report("abi_write", syscall(SYS_write, fd, "alpha", 5UL) == 5, 0);
    report("abi_lseek", syscall(SYS_lseek, fd, -2L, SEEK_END) == 3, 0);
    report("abi_read", syscall(SYS_read, fd, buf, sizeof(buf)) == 2 &&
           memcmp(buf, "ha", 2) == 0 && syscall(SYS_read, fd, buf, 1UL) == 0, 0);
    report("abi_pwrite64", syscall(SYS_pwrite64, fd, "A", 1UL, 0L) == 1 &&
           lseek((int)fd, 0, SEEK_CUR) == 5, 0);
    report("abi_pread64", syscall(SYS_pread64, fd, buf, sizeof(buf), 0L) == 5 &&
           memcmp(buf, "Alpha", 5) == 0 && lseek((int)fd, 0, SEEK_CUR) == 5, 0);
    report("abi_fstat", syscall(SYS_fstat, fd, &st) == 0 && S_ISREG(st.st_mode) &&
           st.st_size == 5 && st.st_nlink == 1, 0);
    report("abi_ftruncate", syscall(SYS_ftruncate, fd, 2L) == 0 &&
           pread((int)fd, buf, sizeof(buf), 0) == 2 && memcmp(buf, "Al", 2) == 0, 0);

    long copy = syscall(SYS_dup, fd);
    report("abi_dup", copy >= 0 && copy != fd && lseek((int)copy, 1, SEEK_SET) == 1 &&
           lseek((int)fd, 0, SEEK_CUR) == 1, 0);
    report("abi_fcntl", syscall(SYS_fcntl, copy, F_SETFD, FD_CLOEXEC) == 0 &&
           syscall(SYS_fcntl, copy, F_GETFD, 0L) == FD_CLOEXEC &&
           syscall(SYS_fcntl, fd, F_GETFD, 0L) == 0, 0);
    report("abi_dup2", copy >= 0 && syscall(SYS_dup2, copy, copy) == copy &&
           fcntl((int)copy, F_GETFD) == FD_CLOEXEC, 0);
    report("abi_close", syscall(SYS_close, copy) == 0 &&
           syscall(SYS_close, copy) == -1 && errno == EBADF, 0);

    report("abi_mkdir", syscall(SYS_mkdir, "abi-dir", 0700) == 0 &&
           syscall(SYS_mkdir, "abi-dir", 0700) == -1 && errno == EEXIST, 0);
    report("abi_rename", syscall(SYS_rename, "abi-file", "abi-dir/file") == 0 &&
           access("abi-file", F_OK) == -1 && errno == ENOENT && access("abi-dir/file", F_OK) == 0, 0);
    report("abi_getcwd", syscall(SYS_getcwd, buf, 1UL) == -1 && errno == ERANGE &&
           syscall(SYS_getcwd, buf, sizeof(buf)) > 1 && buf[0] == '/', 0);
    char cwd[64] = {0};
    int changed = syscall(SYS_chdir, "abi-dir") == 0;
    int inside = changed && access("file", F_OK) == 0;
    int restored = changed && syscall(SYS_chdir, "..") == 0;
    report("abi_chdir", inside && restored && getcwd(cwd, sizeof(cwd)) && strcmp(buf, cwd) == 0, 0);
    if (changed && !restored && buf[0] == '/') chdir(buf);
    int nonempty = syscall(SYS_rmdir, "abi-dir") == -1 && errno == ENOTEMPTY;
    report("abi_unlink", syscall(SYS_unlink, "abi-dir/file") == 0 &&
           access("abi-dir/file", F_OK) == -1 && errno == ENOENT &&
           pread((int)fd, buf, sizeof(buf), 0) == 2 && memcmp(buf, "Al", 2) == 0, 0);
    report("abi_rmdir", nonempty && syscall(SYS_rmdir, "abi-dir") == 0, 0);
    if (fd >= 0) close((int)fd);

    int pipefd[2] = {-1, -1};
    int created = syscall(SYS_pipe2, pipefd, O_CLOEXEC | O_NONBLOCK) == 0;
    int flags = created ? fcntl(pipefd[0], F_GETFL) : -1;
    report("abi_pipe2", flags >= 0 && (flags & O_NONBLOCK) &&
           fcntl(pipefd[0], F_GETFD) == FD_CLOEXEC && read(pipefd[0], buf, 1) == -1 &&
           errno == EAGAIN, 0);
    struct pollfd pollfd = {.fd = pipefd[0], .events = POLLIN};
    report("abi_poll", created && syscall(SYS_poll, &pollfd, 1UL, 0) == 0 &&
           write(pipefd[1], "p", 1) == 1 && syscall(SYS_poll, &pollfd, 1UL, 0) == 1 &&
           pollfd.revents == POLLIN, 0);
    if (created) {
        close(pipefd[0]);
        close(pipefd[1]);
    }
    unlink("abi-file");
    unlink("abi-dir/file");
    rmdir("abi-dir");
}
