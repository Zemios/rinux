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

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    printf("CONFORMANCE_START\n");

    /* 1. fichero: open/write/read/close */
    {
        const char *path = "/tmp/rinux-conformance.txt";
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
        int ok = (stat("/tmp/rinux-conformance.txt", &st) == 0) && st.st_size == 10;
        result("stat_size", ok, 0);
    }

    /* 3. mkdir/rmdir */
    {
        int ok = (mkdir("/tmp/rinux-dir", 0755) == 0) && (rmdir("/tmp/rinux-dir") == 0);
        result("mkdir_rmdir", ok, 0);
    }

    /* 4. rename */
    {
        int ok = (rename("/tmp/rinux-conformance.txt", "/tmp/rinux-renamed.txt") == 0) &&
                 (access("/tmp/rinux-renamed.txt", F_OK) == 0);
        result("rename", ok, 0);
    }

    /* 5. unlink */
    {
        int ok = (unlink("/tmp/rinux-renamed.txt") == 0) && (access("/tmp/rinux-renamed.txt", F_OK) != 0);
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
            waitpid(pid, &status, 0);
            ok = (n == 2) && strcmp(buf, "ab") == 0;
            close(fds[0]);
        }
        result("pipe_fork", ok, 0);
    }

    /* 9. dup2 */
    {
        int ok = 0;
        int fd = open("/tmp/rinux-dup.txt", O_CREAT | O_TRUNC | O_WRONLY, 0644);
        if (fd >= 0) {
            int saved = dup(1);
            if (saved >= 0 && dup2(fd, 1) == 1) {
                printf("via-dup2");
                fflush(stdout);
                dup2(saved, 1);
                close(saved);
            }
            close(fd);
            struct stat st;
            ok = (stat("/tmp/rinux-dup.txt", &st) == 0 && st.st_size == 8);
            unlink("/tmp/rinux-dup.txt");
        }
        result("dup2", ok, 0);
    }

    /* 10. getcwd/chdir */
    {
        char cwd[256] = {0};
        int ok = (chdir("/tmp") == 0) && (getcwd(cwd, sizeof(cwd)) != NULL) && strcmp(cwd, "/tmp") == 0;
        if (chdir("/") != 0) ok = 0;
        result("chdir_getcwd", ok, 0);
    }

    /* 11. mmap anonimo */
    {
        int ok = 0;
        char *p = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        if (p != MAP_FAILED) {
            p[0] = 'x'; p[4095] = 'y';
            ok = (p[0] == 'x' && p[4095] == 'y');
            munmap(p, 4096);
        }
        result("mmap_anon", ok, 0);
    }

    /* 12. nanosleep: al menos 50 ms */
    {
        struct timespec ts = {0, 100 * 1000 * 1000};
        struct timespec t0, t1;
        clock_gettime(CLOCK_MONOTONIC, &t0);
        int rc = nanosleep(&ts, NULL);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        long ms = (t1.tv_sec - t0.tv_sec) * 1000 + (t1.tv_nsec - t0.tv_nsec) / 1000000;
        result("nanosleep", rc == 0 && ms >= 50, 0);
    }

    /* 13. senales */
    {
        struct sigaction sa;
        memset(&sa, 0, sizeof(sa));
        sa.sa_handler = on_usr1;
        sigaction(SIGUSR1, &sa, NULL);
        raise(SIGUSR1);
        result("signal_usr1", got_signal == 1, 0);
    }

    /* 14. tiempo */
    {
        struct timeval tv;
        int ok = gettimeofday(&tv, NULL) == 0 && tv.tv_sec > 0;
        result("gettimeofday", ok, 0);
    }

    /* 15. /proc/self/exe (necesita procfs montado) */
    {
        char buf[512];
        ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
        if (n < 0 && (errno == ENOENT || errno == EACCES)) {
            result("proc_self_exe", 0, 1);
        } else if (n > 0) {
            buf[n] = 0;
            /* debe apuntar al binario real, no a un script o a /init */
            int ok = strstr(buf, "/init") == NULL && buf[0] == '/';
            result("proc_self_exe", ok, 0);
        } else {
            result("proc_self_exe", 0, 0);
        }
    }

    printf("RESULT pass=%d fail=%d skip=%d\n", passes, fails, skips);
    printf("CONFORMANCE_END\n");
    return fails;
}
