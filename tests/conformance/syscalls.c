/* Rinux conformance probe: subset POSIX que debe comportarse igual en Linux y en Rinux.
 *
 * Salida: una linea "TEST <nombre> PASS|FAIL|SKIP" por prueba y un resumen final.
 * Codigo de salida = numero de fallos (0 = todo bien).
 *
 * Se compila estatico para no depender del enlazador dinamico del sistema bajo prueba.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "abi.h"

static int fails = 0;
static int passes = 0;
static int skips = 0;

static void result(const char *name, int ok, int skip) {
    if (skip) { skips++; printf("TEST %s SKIP\n", name); return; }
    if (ok) { passes++; printf("TEST %s PASS\n", name); }
    else    { fails++;  printf("TEST %s FAIL\n", name); }
    fflush(stdout);
}

static volatile sig_atomic_t got_signal = 0;
static void on_usr1(int sig) { (void)sig; got_signal = 1; }

int main(int argc, char **argv) {
    setvbuf(stdout, NULL, _IONBF, 0);
    /* puts() can split the newline into a second write. With serial syscall
     * tracing enabled, a kernel trace would then appear inside the record. */
    static const char start[] = "CONFORMANCE_START\n";
    if (write(STDOUT_FILENO, start, sizeof(start) - 1) != sizeof(start) - 1) return 1;

    /* Never truncate a shared path, including during parallel host runs. */
    char dir[] = "/tmp/rinux-conformance.XXXXXX";
    if (!mkdtemp(dir) || chdir(dir) != 0) {
        perror("create test directory");
        return 1;
    }

    /* 1. fichero: open/write/read/close */
    {
        const char *path = "sample";
        int ok = 0;
        int fd = open(path, O_CREAT | O_TRUNC | O_RDWR, 0644);
        if (fd >= 0) {
            const char *msg = "hola-rinux";
            if (write(fd, msg, strlen(msg)) == (ssize_t)strlen(msg)) {
                lseek(fd, 0, SEEK_SET);
                char buf[64] = {0};
                ssize_t n = read(fd, buf, sizeof(buf) - 1);
                ok = (n == (ssize_t)strlen(msg)) && strcmp(buf, msg) == 0;
            }
            close(fd);
        }
        result("file_rw", ok, 0);
    }

    /* 2. stat: tamano correcto */
    {
        struct stat st;
        int ok = (stat("sample", &st) == 0) && st.st_size == 10;
        result("stat_size", ok, 0);
    }

    /* 3. mkdir/rmdir */
    {
        int ok = (mkdir("subdir", 0755) == 0) && (rmdir("subdir") == 0);
        result("mkdir_rmdir", ok, 0);
    }

    /* 4. rename */
    {
        int ok = (rename("sample", "renamed") == 0) &&
                 (access("renamed", F_OK) == 0);
        result("rename", ok, 0);
    }

    /* 5. unlink */
    {
        int ok = (unlink("renamed") == 0) && (access("renamed", F_OK) == -1 && errno == ENOENT);
        result("unlink", ok, 0);
    }

    /* 6. getpid/getppid */
    {
        int ok = getpid() > 0 && getppid() >= 0;
        result("getpid", ok, 0);
    }

    /* 7. fork + waitpid con codigo de salida */
    {
        int ok = 0;
        pid_t pid = fork();
        if (pid == 0) _exit(42);
        if (pid > 0) {
            int status = 0;
            if (waitpid(pid, &status, 0) == pid && WIFEXITED(status) && WEXITSTATUS(status) == 42) ok = 1;
        }
        result("fork_wait_exit", ok, 0);
    }

    /* 8. pipe entre procesos */
    {
        int ok = 0;
        int fds[2];
        if (pipe(fds) == 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(fds[0]);
                if (write(fds[1], "ab", 2) != 2) _exit(1);
                _exit(0);
            }
            close(fds[1]);
            char buf[8] = {0};
            ssize_t n = read(fds[0], buf, sizeof(buf) - 1);
            int status = 0;
            ok = pid > 0 && waitpid(pid, &status, 0) == pid && WIFEXITED(status) &&
                 WEXITSTATUS(status) == 0 && n == 2 && strcmp(buf, "ab") == 0;
            close(fds[0]);
        }
        result("pipe_fork", ok, 0);
    }

    /* 9. dup2 */
    {
        int ok = 0;
        int fd = open("dup", O_CREAT | O_TRUNC | O_WRONLY, 0644);
        if (fd >= 0) {
            int saved = dup(1);
            if (saved >= 0 && dup2(fd, 1) == 1) {
                printf("via-dup2");
                fflush(stdout);
                ok = dup2(saved, 1) == 1;
            }
            if (saved >= 0) close(saved);
            close(fd);
            struct stat st;
            ok = ok && (stat("dup", &st) == 0 && st.st_size == 8);
            unlink("dup");
        }
        result("dup2", ok, 0);
    }

    /* 10. getcwd/chdir */
    {
        char cwd[256] = {0};
        int ok = (chdir("/tmp") == 0) && (getcwd(cwd, sizeof(cwd)) != NULL) && strcmp(cwd, "/tmp") == 0;
        if (chdir(dir) != 0) {
            perror("restore test directory");
            return 1;
        }
        result("chdir_getcwd", ok, 0);
    }

    /* 11. mmap anonimo */
    {
        int ok = 0;
        char *p = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        if (p != MAP_FAILED) {
            p[0] = 'x'; p[4095] = 'y';
            ok = (p[0] == 'x' && p[4095] == 'y');
            ok = munmap(p, 4096) == 0 && ok;
        }
        result("mmap_anon", ok, 0);
    }

    /* 12. nanosleep: al menos 50 ms */
    {
        struct timespec ts = {0, 100 * 1000 * 1000};
        struct timespec t0 = {0}, t1 = {0};
        int started = clock_gettime(CLOCK_MONOTONIC, &t0);
        int rc = nanosleep(&ts, NULL);
        int ended = clock_gettime(CLOCK_MONOTONIC, &t1);
        long ms = (t1.tv_sec - t0.tv_sec) * 1000 + (t1.tv_nsec - t0.tv_nsec) / 1000000;
        result("nanosleep", started == 0 && rc == 0 && ended == 0 && ms >= 50, 0);
    }

    /* 13. senales */
    {
        struct sigaction sa;
        memset(&sa, 0, sizeof(sa));
        sa.sa_handler = on_usr1;
        int ok = sigemptyset(&sa.sa_mask) == 0 && sigaction(SIGUSR1, &sa, NULL) == 0 &&
                 raise(SIGUSR1) == 0 && got_signal == 1;
        result("signal_usr1", ok, 0);
    }

    /* 14. tiempo */
    {
        struct timeval tv;
        int ok = gettimeofday(&tv, NULL) == 0 && tv.tv_sec > 0;
        result("gettimeofday", ok, 0);
    }

    /* 15. /proc/self/exe (necesita procfs montado) */
    {
        char buf[4096];
        ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
        if (n < 0 && (errno == ENOENT || errno == EACCES)) {
            result("proc_self_exe", 0, 1);
        } else if (n > 0) {
            buf[n] = 0;
            /* debe apuntar al binario real, no a un script o a /init */
            int ok = argc > 0 && buf[0] == '/' && strcmp(buf, argv[0]) == 0;
            result("proc_self_exe", ok, 0);
        } else {
            result("proc_self_exe", 0, 0);
        }
    }

    /* 16. Opening a missing file must fail for the right reason. */
    {
        int fd = open("missing", O_RDONLY);
        result("open_enoent", fd == -1 && errno == ENOENT, 0);
        if (fd >= 0) close(fd);
    }

    /* 17-19. Check positional I/O and truncation without sharing case state. */
    {
        char c = 0;
        int fd = open("read", O_CREAT | O_EXCL | O_RDWR, 0600);
        int ok = fd >= 0 && write(fd, "abc", 3) == 3 && pread(fd, &c, 1, 1) == 1 &&
                 c == 'b' && lseek(fd, 0, SEEK_CUR) == 3;
        result("pread_offset", ok, 0);
        if (fd >= 0) close(fd);
        unlink("read");
    }
    {
        char buf[3] = {0};
        int fd = open("write", O_CREAT | O_EXCL | O_RDWR, 0600);
        int ok = fd >= 0 && write(fd, "abc", 3) == 3 && pwrite(fd, "z", 1, 1) == 1 &&
                 lseek(fd, 0, SEEK_CUR) == 3 && lseek(fd, 0, SEEK_SET) == 0 &&
                 read(fd, buf, 3) == 3 && memcmp(buf, "azc", 3) == 0;
        result("pwrite_offset", ok, 0);
        if (fd >= 0) close(fd);
        unlink("write");
    }
    {
        struct stat st;
        int fd = open("truncate", O_CREAT | O_EXCL | O_RDWR, 0600);
        int ok = fd >= 0 && write(fd, "abcd", 4) == 4 && ftruncate(fd, 2) == 0 &&
                 fstat(fd, &st) == 0 && st.st_size == 2 && lseek(fd, 0, SEEK_CUR) == 4;
        result("ftruncate_size", ok, 0);
        if (fd >= 0) close(fd);
        unlink("truncate");
    }

    /* 20. The close-on-exec flag belongs to the descriptor, not the file. */
    {
        int fd = open("flags", O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC, 0600);
        int copy = fd < 0 ? -1 : dup(fd);
        int ok = copy >= 0 && fcntl(fd, F_GETFD) == FD_CLOEXEC && fcntl(copy, F_GETFD) == 0;
        result("dup_cloexec", ok, 0);
        if (copy >= 0) close(copy);
        if (fd >= 0) close(fd);
        unlink("flags");
    }

    /* 21. poll with zero timeout must distinguish an empty and a readable pipe. */
    {
        int fds[2], ok = 0;
        if (pipe(fds) == 0) {
            struct pollfd p = {.fd = fds[0], .events = POLLIN};
            ok = poll(&p, 1, 0) == 0 && write(fds[1], "x", 1) == 1 &&
                 poll(&p, 1, 0) == 1 && p.revents == POLLIN;
            close(fds[0]);
            close(fds[1]);
        }
        result("poll_readable", ok, 0);
    }

    /* 22. EOF must follow the buffered byte once the last writer is gone. */
    {
        int fds[2], ok = 0;
        char c = 0;
        if (pipe(fds) == 0) {
            int wrote = write(fds[1], "x", 1) == 1;
            ok = close(fds[1]) == 0 && wrote && read(fds[0], &c, 1) == 1 &&
                 c == 'x' && read(fds[0], &c, 1) == 0;
            close(fds[0]);
        }
        result("pipe_eof", ok, 0);
    }

    check_abi(result);

    unlink("sample");
    unlink("renamed");
    rmdir("subdir");
    if (chdir("/") != 0 || rmdir(dir) != 0) {
        perror("remove test directory");
        return 1;
    }
    printf("RESULT pass=%d fail=%d skip=%d\n", passes, fails, skips);
    static const char end[] = "CONFORMANCE_END\n";
    if (write(STDOUT_FILENO, end, sizeof(end) - 1) != sizeof(end) - 1) return 1;
    return fails;
}
