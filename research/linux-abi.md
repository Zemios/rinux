# Superficie ABI Linux x86-64 que Rinux debe reproducir

Fuente: host Ubuntu 24.04 (kernel 6.6.87, WSL2) + upstream torvalds/linux master. Evidencia = comando/URL. Lo no verificado = UNVERIFIED.

## 1. Superficie de syscalls

| Fuente | Comando | Resultado |
|---|---|---|
| Host /usr/include/x86_64-linux-gnu/asm/unistd_64.h | `grep -c '^#define __NR'` | 385 defines distintos |
| Host max __NR | `... | grep -oE '[0-9]+$' | sort -n | tail -1` | 471 (huecos por syscalls retiradas) |
| Upstream master arch/x86/entry/syscalls/syscall_64.tbl (URL raw.githubusercontent.com/torvalds/linux/master/...) | `grep -vE '^(#|$)' | wc -l` | 422 entradas (339 common + 47 "64" + 36 x32) |
| Upstream distinct names | awk $3 | sort -u | 386 |
| Upstream max nr | 547 | |
| Diferencia host vs upstream | comm -23 | upstream tiene 1 extra: fchroot |

Conclusion: superficie real ~385-386 nombres de syscall en x86-64 (native 64-bit). El .tbl suma 422 lineas porque incluye ABI x32 y syscalls retiradas.

### Pareto empirico (tracer ptrace propio, /tmp/tracer.c)

Tracer propio (PTRACE_SYSCALL contando orig_rax) sobre 5 programas reales:

| Programa | Syscalls distintas |
|---|---|
| /bin/true | 17 |
| /usr/bin/busybox ls /tmp | 22 |
| /tmp/p (pthread+socket+file) | 25 |
| /bin/ls /tmp | 31 |
| python3 -c print | 35 |
| Union de los 5 | 47 |

Union (47): read, write, open, close, fstat, poll, lseek, mmap, mprotect, munmap, brk, rt_sigaction, rt_sigprocmask, ioctl, pread64, access, madvise, socket, connect, fcntl, getcwd, readlink, getuid, getgid, setuid, setgid, geteuid, getegid, sigaltstack, statfs, prctl, arch_prctl, gettid, futex, sched_getaffinity, getdents64, set_tid_address, exit_group, openat, newfstatat, readlinkat, set_robust_list, prlimit64, getrandom, statx, rseq, clone3.

Conclusion: ~40-47 syscalls cubren el runtime de programas reales en userspace (glibc 2.43 + binarios tipicos). El resto son subsistemas (red, ipc, fs avanzado, namespaces, io_uring, perf, bpf).

### Lo que glibc/musl/busybox realmente llaman

- glibc 2.43: usa vDSO para clock_gettime/gettimeofday/time/getcpu (no syscall), rseq (AT_RSEQ_*), set_robust_list, arch_prctl(ARCH_SET_FS) en startup, futex para pthreads, clone3 para threads.
- musl: camino mas corto; lista de syscalls usadas esta en musl src/internal/syscall.h (UNVERIFIED en host, no musl instalado; referencia externa).
- busybox 1.37.0 estatico: 22 syscalls distintas para "ls"; sin dependencias dinamicas (ldd = not a dynamic executable).

## 2. Nucleo minimo viable (tabla ordenada)

Orden de implementacion recomendado (dependencias):

| # | Syscall / grupo | Para que | Evidencia |
|---|---|---|---|
| 1 | read, write, openat, close, lseek | I/O basico | tracer union |
| 2 | fstat, newfstatat, statx | metadata | tracer union; statx syscall nr 332 |
| 3 | mmap, mprotect, munmap, brk, madvise | memoria | tracer union |
| 4 | arch_prctl(ARCH_SET_FS/GS), set_tid_address, prctl | TLS/threads | prctl.h defines ARCH_SET_FS 0x1002; tracer |
| 5 | rt_sigaction, rt_sigprocmask, rt_sigreturn, sigaltstack | senales | tracer union |
| 6 | clone3 (o clone), futex, set_robust_list, rseq | pthreads | tracer union; futex.h FUTEX_*; rseq.h |
| 7 | getdents64, access, readlinkat, getcwd, statfs | FS navegacion | tracer union |
| 8 | ioctl, fcntl, poll | control FD | tracer union |
| 9 | socket, connect (minimo) | red basica | tracer union (p) |
| 10 | exit_group, getrandom, prlimit64, getuid/gid/euid/egid, gettid | proceso/entropia | tracer union |
| 11 | pread64, sched_getaffinity | optimizacion | tracer union |

## 3. Trampas de ABI

- Syscall return: rax = resultado o -errno (negativo). glibc convierte a errno global y devuelve -1. Convencion Linux. Fuente: ABI x86-64 System V + kernel entry.
- errno: numeracion asm-generic (EPERM=1 ... EHWPOISON=133, ENOSYS=38). Lista en /usr/include/asm-generic/errno-base.h y errno.h (verificado).
- ERESTARTSYS=512, ERESTARTNOINTR=513, ERESTARTNOHAND=514, ERESTART_RESTARTBLOCK=516 (constantes internas del kernel, include/linux/errno.h; NO estan en UAPI). Senales interrumpen syscalls y el kernel reinicia segun sa_flags/SA_RESTART.
- struct stat (UAPI x86-64): 144 bytes? No: kernel struct stat (asm/stat.h) tiene st_dev(8)+st_ino(8)+st_nlink(8)+st_mode(4)+st_uid(4)+st_gid(4)+__pad0(4)+st_rdev(8)+st_size(8)+st_blksize(8)+st_blocks(8)+st_atime(8)+st_atime_nsec(8)+st_mtime(8)+st_mtime_nsec(8)+st_ctime(8)+st_ctime_nsec(8)+__unused[3](24) = 144 bytes. glibc expone su propio struct stat (tambien 144 bytes en este host, verificado: sizeof=144) pero layout con st_nlink en offset 16 vs kernel offset 16? Verificado: glibc st_nlink off=16. Coinciden mayormente pero el kernel manda bytes crudos; glibc puede reempaquetar. Trampa: usar struct stat de glibc en el kernel rompe.
- statx: 256 bytes, layout verificado (stx_mask off0, ..., stx_mtime off112, stx_rdev_major off128, stx_mnt_id off144, stx_dio_* off152/156). struct statx_timestamp=16 (tv_sec s64, tv_nsec u32, __reserved s32).
- timespec: 16 bytes (tv_sec i64 + tv_nsec i64). time_t 64-bit.
- signal frame: struct sigcontext (x86-64) 200+ bytes con todos los registros + fpstate; ucontext_t=968 bytes, mcontext_t=256 (verificado). rt_sigframe incluye siginfo + ucontext + FP state (XSAVE). Trampa: layout exacto del frame de senal es ABI; glibc/ucontext dependen.
- TLS/FSGSBASE: arch_prctl(ARCH_SET_FS) establece base FS (glibc usa esto para TCB). Sin FSGSBASE instructions, usar MSR (rdmsr/wrmsr) lento. glibc 2.34+ puede usar FSGSBASE si CPU lo soporta. Trampa: TCB layout de glibc (fs:0 = TCB pointer) debe respetarse.
- vDSO: exporta clock_gettime, gettimeofday, clock_getres, time, getcpu, __vdso_sgx_enter_enclave (verificado via ELF parsing de AT_SYSINFO_EHDR). El kernel debe mapear vDSO y publicar AT_SYSINFO_EHDR. Sin vDSO, glibc cae a syscall (mas lento pero funciona).
- futex: FUTEX_WAIT/WAKE/REQUEUE/CMP_REQUEUE/WAKE_OP/LOCK_PI/UNLOCK_PI/TRYLOCK_PI/WAIT_BITSET/WAKE_BITSET/WAIT_REQUEUE_PI/CMP_REQUEUE_PI/LOCK_PI2 + flags PRIVATE/CLOCK_REALTIME. PI futexes (FUTEX_LOCK_PI) requieren kernel tracking de owner (rt_mutex). Trampa: implementar futex sin PI rompe pthread mutexes robustos y priority inheritance.
- rseq: struct rseq registrada via syscall rseq; AT_RSEQ_FEATURE_SIZE/AT_RSEQ_ALIGN en auxv; glibc usa para sched_getcpu optimizado. Trampa: si se anuncia AT_RSEQ_* sin soporte real, crash.
- auxv AT_*: AT_PHDR, AT_PHENT, AT_PHNUM, AT_PAGESZ, AT_BASE, AT_FLAGS, AT_ENTRY, AT_UID/EUID/GID/EGID, AT_SECURE, AT_RANDOM (16 bytes), AT_HWCAP, AT_HWCAP2, AT_CLKTCK, AT_PLATFORM, AT_BASE_PLATFORM, AT_EXECFN, AT_SYSINFO, AT_SYSINFO_EHDR, AT_RSEQ_* (verificado en /usr/include/linux/auxvec.h). Falta cualquiera rompe ld-linux.
- ptrace: PTRACE_TRACEME/SYSCALL/GETREGS/SETREGS/CONT/SINGLESTEP/ATTACH/DETACH + registros user_regs_struct. Necesario para debuggers/strace.
- /proc/self/maps, /proc/self/exe, /proc/self/auxv, /proc/self/status, /proc/cpuinfo, /proc/meminfo: glibc/ld-linux los leen en startup. Sin ellos fallan.
- clone/clone3 flags: CLONE_VM, CLONE_FS, CLONE_FILES, CLONE_SIGHAND, CLONE_THREAD, CLONE_SYSVSEM, CLONE_SETTLS, CLONE_PARENT_SETTID, CLONE_CHILD_CLEARTID, CLONE_DETACHED, CLONE_UNTRACED. CLONE_SETTLS pasa el TLS base.
- señal: SA_RESTART, SA_SIGINFO, SA_ONSTACK, SA_NODEFER, SA_RESETHAND; sigaltstack; signalfd/eventfd/timerfd (subsistema).
- restart semantics: syscalls reiniciables devuelven -ERESTARTSYS internamente; kernel convierte a -EINTR o reinicia segun mascara.

## 4. Niveles de compatibilidad

| Nivel | Requiere | Coste estimado |
|---|---|---|
| (a) static musl | syscalls ~47 de la union + vDSO + auxv + /proc basico + ELF load + arch_prctl | Bajo: nucleo minimo |
| (b) dynamic glibc | (a) + ld-linux + /proc/self/* + AT_* completo + TLS + vDSO + stat/auxv + dlopen | Medio: linker dinamico |
| (c) multi-thread | (b) + clone3/clone + futex (incl. PI) + rseq + robust list + set_tid_address | Medio-alto: concurrencia |
| (d) browser | (c) + namespaces (unshare,setns,clone flags) + seccomp + io_uring + shm/memfd + DRM/KMS + epoll + timerfd + eventfd + netlink + cgroups | Alto: subsistemas enteros |
| (e) container runtime | (d) + cgroups v2 + namespaces + overlayfs + netlink + pivot_root + capabilities + seccomp-bpf + mount propagation | Muy alto: virtualizacion de recursos |

## 5. Validacion

- LTP (Linux Test Project): 3000+ tests (release Jan 2026, fuente LWN/announcement). Licencia GPL-2.0. Correr contra kernel no-Linux: requiere bootear Rinux en VM (QEMU) y ejecutar LTP sobre el guest; LTP asume ABI Linux exacta. Obstacle: LTP incluye tests de hardware/drivers/fs especificos; muchos fallaran por falta de subsistema, no por ABI.
- kselftest: 127 directorios de tests en tools/testing/selftests (verificado via GitHub API torvalds/linux contents). Se compila con kernel headers; corre en userspace contra kernel booteado. Obstacle: depende de features nuevas; tests de hardware.
- syzkaller: fuzzer de syscalls. Soporta OS no-Linux mediante "new OS support" (docs/adding_new_os_support.md): executor_GOOS.h (os_init, execute_syscall), build.go, report, pkg/host, sys/GOOS, targets.go, vm/qemu. Obstacle: requiere KCOV (cobertura) en el kernel y una imagen booteable; sin cobertura degenera en fuzzing ciego. Para Rinux, reutilizar target Linux solo si ABI identica y se expone KCOV.
- Obstacle comun: sin KCOV/KASAN ni VM funcional, syzkaller no aporta. LTP/kselftest requieren boot real.

## 6. Licencias y UAPI

Hecho (verificado):
- COPYING del kernel: "SPDX-License-Identifier: GPL-2.0 WITH Linux-syscall-note".
- Linux-syscall-note (LICENSES/exceptions/Linux-syscall-note): "This copyright does *not* cover user programs that use kernel services by normal system calls - this is merely considered normal use of the kernel, and does *not* fall under the heading of derived work." (fetched 2026-11-30).
- Headers UAPI llevan "SPDX-License-Identifier: GPL-2.0 WITH Linux-syscall-note" (verificado en /usr/include/linux/stat.h, auxvec.h, asm/stat.h, errno-base.h).
- Google v. Oracle (2021): la Corte Suprema de EE.UU. sostuvo que copiar una API (declaraciones) puede ser uso justo; refuerza que interfaces funcionales son hechos no protegibles (UNVERIFIED aplicacion directa a ABIs de kernel; es jurisprudencia sobre Java SE API). Usar como contexto, no como consejo legal.

Incertidumbre legal (no es asesoramiento):
- Copiar numeros de syscall, layouts de struct y constantes de headers UAPI (que llevan la excepcion Linux-syscall-note) esta expresamente permitido por el propio texto de la excepcion para programas de usuario; un kernel que reimplementa la ABI se situa en zona gris no resuelta por cortes (no hay precedente directo). Fact: la excepcion existe; opinion: copiar UAPI es el camino estandar (lo hacen glibc, musl, Wine, FreeBSD linuxulator).
- Copiar codigo de implementacion del kernel (no UAPI) = GPL-2.0; prohibido en kernel propietario/cerrado. Rinux en Rust debe reimplementar, no copiar .c.
- Copiar documentacion/man pages del proyecto kernel (GPL) requiere cuidado; preferir escribir docs propias.

Guia de ingenieria (no legal): implementar ABI desde especificacion (man pages, UAPI headers con la nota), nunca copiar .c del kernel; mantener separacion limpia; documentar fuente de cada constante.

## 7. Recomendacion operativa

1. Objetivo v1: nivel (a) static musl + (b) dynamic glibc: implementar las 47 syscalls de la union + vDSO + auxv + /proc minimo. Validar con un binario estatico musl (hello world, ls, python).
2. No intentar (d)/(e) hasta tener (a)-(c) estables; el coste es ordenes de magnitud mayor.
3. Usar LTP subset (syscalls/) como gate de CI una vez booteable en QEMU; syzkaller solo tras KCOV.
4. Medir progreso por "binarios reales que arrancan" (musl static, luego glibc dynamic, luego pthreads), no por conteo de syscalls.
