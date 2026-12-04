# Enlazado dinámico glibc sobre Rinux (2026-12-04)

## Resultado

**Funciona.** Cuatro binarios reales de Ubuntu 24.04, enlazados dinámicamente contra glibc, se
ejecutan sobre Rinux en QEMU:

| Binario | Tipo | Resultado |
|---|---|---|
| `/lib64/ld-linux-x86-64.so.2 --version» | loader | rc=0 |
| `/bin/true» | glibc dinámico | rc=0 |
| `/bin/echo» (coreutils) | glibc dinámico | imprime DYNAMIC_COREUTILS, rc=0 |
| `/bin/dash» | shell POSIX dinámica | DASH_OK, rc=0, pid 8 |
| `/usr/bin/python3» + stdlib | Python 3 dinámico | print(1) → 1, rc=0 |

## Método

`scripts/dynlink.sh» construye un initramfs con:

1. BusyBox estático como `/init» y utilidades.
2. Los binarios reales del host (`cp -L», siguiendo symlinks).
3. **Todas** sus dependencias según `ldd», copiadas a su ruta original
   (`/lib/x86_64-linux-gnu», `/usr/lib/x86_64-linux-gnu»).
4. `/lib64/ld-linux-x86-64.so.2» y `/etc/ld.so.cache».
5. La stdlib de Python (`/usr/lib/python3.*») cuando se prueba Python.

Tamaño resultante: 57 MB de raíz, 21 MB comprimido. Arranca y ejecuta en ~3 s de tiempo de invitado.

## Fallos encontrados por el camino (y su causa real)

| Síntoma | Causa | ¿Es del kernel? |
|---|---|---|
| `/bin/sh: error while loading shared libraries: libselinux.so.1» | el initramfs tenía un `/bin/sh» dinámico sin sus libs (error del script de empaquetado) | no |
| `Fatal Python error: Failed to import encodings module» | faltaba la stdlib de Python | no |
| `WARN: Unimplemented syscall number: 334» | `rseq», no implementada | sí, pero glibc la tolera |

Lección: los dos primeros fallos parecían del kernel y eran del empaquetado. Empaquetar bien es
parte de la compatibilidad, y por eso el test ahora copia dependencias automáticamente desde `ldd».

## Syscalls usadas por la sesión

46 distintas, todas implementadas:

```
ACCESS ARCH_PRCTL BRK CLOCK_NANOSLEEP CLONE CLOSE DUP2 EXECVE EXIT_GROUP FCNTL FSTAT FSTATAT
GETCWD GETDENTS64 GETEGID GETEUID GETGID GETPID GETPPID GETRANDOM GETTID GETUID IOCTL LSEEK
MMAP MOUNT MPROTECT MUNMAP OPEN OPENAT PRCTL PREAD64 PRLIMIT64 READ READLINK READLINKAT RENAME
RT_SIGACTION RT_SIGPROCMASK RT_SIGRETURN SCHED_GETAFFINITY SET_ROBUST_LIST SET_TID_ADDRESS
UNAME WAIT4 WRITE
```

## Qué significa

- **L1 de compatibilidad (enlazado dinámico) deja de estar 'no probado'**: está validado con
  binarios reales, incluida una shell POSIX y un intérprete Python.
- El cuello de botella deja de ser el kernel y pasa a ser **empaquetado y bibliotecas**: qué
  ficheros necesita cada programa y dónde los busca.
- `rseq» sigue sin implementarse y no bloquea a glibc moderna.

## Siguiente paso medible

Probar programas con más dependencias y syscalls menos comunes, en este orden:

1. `git --version» (necesita zlib, pcre2, curl).
2. `python3 -c 'import os, json; print(os.getcwd())'» (más stdlib).
3. coreutils completos (`ls», `cat», `sort»).
4. Un servidor HTTP mínimo en Python (`http.server») — primera prueba de red de extremo a extremo.

Cada uno da un punto de fallo concreto: syscall ausente, librería ausente o comportamiento
incorrecto. Eso es lo que hay que medir, no 'si funciona'.
