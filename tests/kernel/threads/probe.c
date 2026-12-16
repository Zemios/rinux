/* SPDX-License-Identifier: MPL-2.0 */
/* The same static Linux x86-64 binary is run on the host and in Rinux. */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static void check(bool accepted, const char *description, int error) {
    if (!accepted) {
        fprintf(stderr, "pthread probe: %s (%d)\n", description, error);
        exit(EXIT_FAILURE);
    }
}

static void success(int result, const char *operation) {
    check(result == 0, operation, result);
}

static void marker(const char *text) {
    size_t length = strlen(text);
    check(write(STDOUT_FILENO, text, length) == (ssize_t)length, "write marker", errno);
}

struct mutex_probe {
    pthread_mutex_t lock;
    atomic_bool attempted;
    int value;
};

static void *mutex_worker(void *arg) {
    struct mutex_probe *probe = arg;
    int status = pthread_mutex_trylock(&probe->lock);
    check(status == EBUSY, "trylock did not observe the held mutex", status);
    atomic_store_explicit(&probe->attempted, true, memory_order_release);
    success(pthread_mutex_lock(&probe->lock), "worker mutex lock");
    check(probe->value == 1, "worker acquired before the parent wrote", probe->value);
    probe->value = 2;
    success(pthread_mutex_unlock(&probe->lock), "worker mutex unlock");
    return NULL;
}

static void check_mutex(void) {
    struct mutex_probe probe = {
        .lock = PTHREAD_MUTEX_INITIALIZER,
        .attempted = false,
        .value = 0,
    };
    pthread_t thread;
    success(pthread_mutex_lock(&probe.lock), "parent mutex lock");
    success(pthread_create(&thread, NULL, mutex_worker, &probe), "create mutex worker");
    for (unsigned attempt = 0; !atomic_load_explicit(&probe.attempted, memory_order_acquire);
         attempt++) {
        check(attempt < 1000, "mutex worker did not run", 0);
        const struct timespec delay = {.tv_nsec = 1000000L};
        check(nanosleep(&delay, NULL) == 0, "wait for mutex worker", errno);
    }
    probe.value = 1;
    success(pthread_mutex_unlock(&probe.lock), "parent mutex unlock");
    success(pthread_join(thread, NULL), "join mutex worker");
    check(probe.value == 2, "wrong shared value after join", probe.value);
    success(pthread_mutex_destroy(&probe.lock), "destroy mutex");
    marker("THREADS_MUTEX_PASS\n");
}

struct condition_probe {
    pthread_mutex_t lock;
    pthread_cond_t ready;
    pthread_cond_t start;
    bool waiting;
    bool release;
    bool observed;
};

static void *condition_worker(void *arg) {
    struct condition_probe *probe = arg;
    success(pthread_mutex_lock(&probe->lock), "condition worker mutex lock");
    probe->waiting = true;
    success(pthread_cond_signal(&probe->ready), "signal worker readiness");
    while (!probe->release) {
        success(pthread_cond_wait(&probe->start, &probe->lock), "worker waits for start");
    }
    probe->observed = true;
    success(pthread_mutex_unlock(&probe->lock), "condition worker mutex unlock");
    return NULL;
}

static void check_condition(void) {
    struct condition_probe probe = {
        .lock = PTHREAD_MUTEX_INITIALIZER,
        .ready = PTHREAD_COND_INITIALIZER,
        .start = PTHREAD_COND_INITIALIZER,
    };
    pthread_t thread;
    success(pthread_mutex_lock(&probe.lock), "condition parent lock");
    success(pthread_create(&thread, NULL, condition_worker, &probe), "create condition worker");
    while (!probe.waiting) {
        success(pthread_cond_wait(&probe.ready, &probe.lock), "parent waits for readiness");
    }
    check(!probe.observed, "condition worker ran without a signal", 0);
    probe.release = true;
    success(pthread_cond_signal(&probe.start), "wake condition worker");
    success(pthread_mutex_unlock(&probe.lock), "condition parent unlock");
    success(pthread_join(thread, NULL), "join condition worker");
    check(probe.observed, "worker did not wake", 0);
    success(pthread_cond_destroy(&probe.start), "destroy start condition");
    success(pthread_cond_destroy(&probe.ready), "destroy readiness condition");
    success(pthread_mutex_destroy(&probe.lock), "destroy condition mutex");
    marker("THREADS_CONDITION_PASS\n");
}

static void check_timeout(void) {
    pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
    pthread_condattr_t attr;
    pthread_cond_t cond;
    success(pthread_condattr_init(&attr), "init condition attributes");
    success(pthread_condattr_setclock(&attr, CLOCK_MONOTONIC), "choose a monotonic clock");
    success(pthread_cond_init(&cond, &attr), "init timed condition");
    success(pthread_condattr_destroy(&attr), "destroy condition attributes");

    success(pthread_mutex_lock(&lock), "lock timeout mutex");
    struct timespec until, end;
    check(clock_gettime(CLOCK_MONOTONIC, &until) == 0, "read initial monotonic time", errno);
    until.tv_nsec += 80000000L;
    if (until.tv_nsec >= 1000000000L) {
        until.tv_sec++;
        until.tv_nsec -= 1000000000L;
    }
    int result;
    do {
        result = pthread_cond_timedwait(&cond, &lock, &until);
    } while (result == 0);
    check(result == ETIMEDOUT, "expected ETIMEDOUT", result);
    check(clock_gettime(CLOCK_MONOTONIC, &end) == 0, "read final monotonic time", errno);
    check(end.tv_sec > until.tv_sec ||
          (end.tv_sec == until.tv_sec && end.tv_nsec >= until.tv_nsec),
          "timed condition returned early", 0);

    success(pthread_mutex_unlock(&lock), "unlock timeout mutex after wait");
    success(pthread_cond_destroy(&cond), "destroy timed condition");
    success(pthread_mutex_destroy(&lock), "destroy timeout mutex");
    marker("THREADS_TIMEOUT_PASS\n");
}

int main(void) {
    marker("THREADS_START\n");
    check_mutex();
    check_condition();
    check_timeout();
    marker("THREADS_END\n");
    return EXIT_SUCCESS;
}
