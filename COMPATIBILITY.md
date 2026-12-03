# COMPATIBILITY

> Solo se anota lo **medido**. Una casilla vacía significa "no probado", no "no funciona".

## Niveles

| Nivel | Descripción | Estado |
|---|---|---|
| L0 | Binario estático (musl/busybox), syscalls básicas | **parcial** — busybox ash corre, ejecuta `uname`, `cat`, `mount` |
| L1 | Dinámico glibc (ld.so, libc.so.6) | no probado |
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
| **`/proc/self/exe` apunta al script, no al intérprete** | rompe busybox y cualquier binario que se re-ejecute (H-12) | bug de la base, causa raíz de H-08 |
| Montaje de `/proc` y `/sys` | **bloqueante**: el montaje devuelve 0 pero el proceso muere (H-08). `/dev` (devtmpfs) sí funciona | bug de la base, tarea P0 |
| Enlazado dinámico | bloquea casi todo el software real | prioridad L1 |

## Metodología (obligatoria)

1. Ejecutar el binario en la imagen de pruebas.
2. Registrar syscalls fallidas (`WARN: Unimplemented syscall`).
3. Comparar comportamiento con Linux (misma versión de binario) en `tests/diff/`.
4. Actualizar esta tabla solo con el resultado de (1)-(3).
