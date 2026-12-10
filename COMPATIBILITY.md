# COMPATIBILITY

> Solo se anota lo **medido**. Una casilla vacía significa "no probado", no "no funciona".

## Niveles

| Nivel | Descripción | Estado |
|---|---|---|
| L0 | Binario estático (musl/busybox), syscalls básicas | **parcial** — busybox ash corre, ejecuta `uname`, `cat`, `mount` |
| L1 | Dinámico glibc (ld.so, libc.so.6) | **validado** — true, echo, dash, python3 (tests/evidence/dynlink-2026-12-04.txt) |
| L2 | Threads reales, futex, señales, `clone` | no probado (se ve `SYS_CLONE`, `SYS_RT_SIGACTION`, `SYS_FUTEX` en traza) |
| L3 | Navegador | fuera de alcance |
| L4 | Contenedores | fuera de alcance |

## Evidencia actual (2026-11-30)

- `/init` (busybox static) ejecuta y escribe en consola: `RINUX_BOOT_COMPLETE`.
- Syscalls observadas en la traza del kernel durante el arranque del initramfs:
  `READ, WRITE, OPENAT, CLOSE, FCNTL, DUP2, BRK, MMAP, MPROTECT, ARCH_PRCTL, SET_TID_ADDRESS,
  SET_ROBUST_LIST, PRLIMIT64, GETRANDOM, READLINKAT, PRCTL, GETUID, CLONE, EXECVE, WAIT4,
  RT_SIGACTION, RT_SIGPROCMASK, UNAME, MOUNT`.
- Syscall **no implementada** observada: **334 (`rseq`)** → `WARN: Unimplemented syscall number: 334`.
- `mount -t devtmpfs` funciona (`rc=0`); `mount -t proc` y `mount -t sysfs` devuelven 0 pero el
  proceso llamante muere después (H-08 de `research/hallazgos-base-asterinas.md`).

## Huecos conocidos

| Hueco | Impacto | Nota |
|---|---|---|
| `rseq` (334) | glibc moderno lo usa al arrancar | warning, no fatal |
| ~~`/proc/self/exe` apuntaba al script~~ | rompía busybox y cualquier binario que se re-ejecute | **corregido** por `patches/0002` (validado: `exe=/bin/busybox`, `EXE_OK`) |
| Montaje de `/proc` y `/sys` | el init aún no los monta; `/dev` (devtmpfs) sí | pendiente de validar tras el arreglo de H-12 |
| Enlazado dinámico | **resuelto** con binarios reales | pendiente empaquetado de dependencias |

## Metodología (obligatoria)

1. Ejecutar el binario en la imagen de pruebas.
2. Registrar syscalls fallidas (`WARN: Unimplemented syscall`).
3. Comparar comportamiento con Linux (misma versión de binario) en `tests/diff/`.
4. Actualizar esta tabla solo con el resultado de (1)-(3).

## Conformidad diferencial medida (2026-12-03)

Mismo binario estático ejecutado en Linux (host) y en Rinux (QEMU), comparando resultado por
prueba. Script: `make conformance`. Informe: `tests/evidence/conformance-20261203-1816.txt`.

| Prueba | Linux | Rinux |
|---|---|---|
| file_rw, stat_size, mkdir_rmdir, rename, unlink | PASS | PASS |
| getpid, fork_wait_exit, pipe_fork, dup2 | PASS | PASS |
| chdir_getcwd, mmap_anon, nanosleep, signal_usr1, gettimeofday | PASS | PASS |
| proc_self_exe (tras el parche 0002) | PASS | PASS |

**Resultado: 15/15 PASS, 0 divergencias, 0 fallos.**

Alcance honesto: binario estático, sin enlazado dinámico, sin hilos POSIX reales, sin red.
Es un subconjunto de L0/L1, no LTP.

## Limitación consciente: `rseq` (syscall 334)

El dispatcher devuelve `ENOSYS`, que es exactamente lo que hace Linux cuando no soporta rseq y lo
que glibc espera: desactiva rseq y sigue. **No se implementa a medias** porque una implementación
parcial (registrar la estructura sin abortar en preempción) haría que glibc usara secciones
críticas sin protección y corrompiera memoria de forma sutil. Requiere hooks del planificador
(actualizar `cpu_id` y abortar al migrar); es una tarea propia, no un stub.

## Aplicaciones reales y red (2026-12-04)

| Programa | Resultado |
|---|---|
| /bin/true, /bin/echo (coreutils) | rc=0 |
| /bin/dash (shell POSIX dinámica) | rc=0 |
| python3 + stdlib | print(1) -> 1, rc=0 |
| git --version | git version 2.53.0, rc=0 |
| python3 -m http.server | no llega a listen (getfqdn); servidor propio minimo: **funciona** (bind a IP concreta) |

| Capacidad de red | Estado | Evidencia |
|---|---|---|
| virtio-net (moderno) | PROB | eth0 con MAC 52:54:00:12:34:56 |
| virtio-net (legacy / I/O BAR) | **BLOQ** | "virtio: I/O BAR is not supported" (H-14) |
| IP por ioctl (ifconfig) | PROB | inet addr:10.0.2.15 |
| IP por netlink (ip addr add) | **VAL** | sin cuelgue; duplicada EXCL -> EEXIST; IP nueva listada (2026-12-04) |
| ruta por defecto (route add) | **FALLA** | rc=1 |
| TCP extremo a extremo | **VAL** | curl host -> slirp -> servidor python invitado: HTTP_BODY_OK, rc=0 x2; pcap con handshake completo y checksums correctos |

Detalle, hipótesis y siguiente paso: research/network-http.md.
