# Parches propuestos a Asterinas

Consulta de solo lectura el 16 de diciembre de 2026 (Europe/Madrid). Los cuatro
PR figuraban **abiertos y sin fusionar**. El estado puede cambiar; cada enlace
lleva al PR original. La base sigue fijada en
[`8c3943b`](../../kernel/base.lock) y conserva en orden los cuatro parches propuestos.
No hay que reenviarlos.

| Parche local | PR | Cabeza consultada | Alcance que se contrasta en Rinux |
|---|---|---|---|
| [0001](../../patches/0001-component-path.patch) | [#4365](https://github.com/asterinas/asterinas/pull/4365) | `15408e5` | Rutas con más de un segmento `src/` |
| [0002](../../patches/0002-proc-exe-interpreter.patch) | [#4364](https://github.com/asterinas/asterinas/pull/4364) | `638e388` | `make repro-exe` y `make repro-procfs` |
| [0003](../../patches/0003-netlink-newaddr-ack.patch) | [#4460](https://github.com/asterinas/asterinas/pull/4460) | `c2b69aa` | `make repro-netlink`, duplicado con EEXIST y alta de la segunda IP |
| [0004](../../patches/0004-wildcard-bind.patch) | [#4461](https://github.com/asterinas/asterinas/pull/4461) | `fe645ae` | `make net-http`, escucha IPv4 en `0.0.0.0` sobre una interfaz |

En los PR de red se compararon las rutas y las líneas añadidas y eliminadas
por fichero con el parche versionado, excluyendo metadatos y contexto del diff.
Coincidieron los 8 ficheros de #4460 y los 3 de #4461. Esto no sustituye las
[pruebas del invitado](../../tests/evidence/README.md) ni demuestra que
el puerto comodín esté registrado en todas las interfaces.

El [parche 0005](../../patches/0005-tsc-coeff-window.patch) solo se mantiene
en Rinux. Su [regresión de reloj](../../tests/evidence/clock-2026-12-16.txt)
no forma parte de estos cuatro PR. Los parches 0006, 0007 y 0008 de ifconfig, bind y ext2
también son locales a Rinux. No se envió ninguna modificación a Asterinas.

## Contexto histórico de las dos primeras propuestas

Los siguientes textos describen la validación original del 3 de diciembre.

## PR 1 — `/proc/<pid>/exe` must report the interpreter for shebang scripts

**Fichero del parche:** `patches/0002-proc-exe-interpreter.patch`

### Título

`procfs: report the interpreter in /proc/pid/exe for shebang scripts`

### Cuerpo

> `/proc/<pid>/exe` currently resolves to the path that was passed to `execve(2)`, not to the ELF
> image that is actually loaded. For a shebang script those differ: Linux reports the interpreter
> (`/bin/sh`), Asterinas reports the script.
>
> This is observable and breaks real software. BusyBox dispatches applets by re-executing
> `/proc/self/exe`; with this bug an applet launch re-runs the script the shell was started with.
>
> Reproduction (minimal initramfs, `/init` is a shell script):
>
> ```sh
> mount -t proc proc /proc
> readlink /proc/self/exe
> ```
>
> - Expected: `/bin/sh` (or whatever the interpreter is)
> - Actual: `/init`
>
> After the fix: `/bin/busybox`, and a BusyBox `sleep` launched from an init script no longer
> loops.
>
> The fix records the loaded ELF instead of the requested path. Two places need it:
> `process/execve.rs` (normal exec) and `process/process/init_proc.rs` (init is created before the
> shebang is resolved, so the program must be resolved first).
>
> Tested: boots in QEMU (UEFI, KVM), 15/15 conformance checks against Linux, `readlink` returns
> the interpreter.

## PR 2 — component path parsing fails when the checkout path contains `src/`

**Fichero del parche:** `patches/0001-component-path.patch`

### Título

`comp-sys/component: match component paths from the last src/ or tests/ segment`

### Cuerpo

> `match_and_call` derives the component key by cutting the registry path at the **first**
> occurrence of `src/`:
>
> ```rust
> str.trim_end_matches(str.get(str.find("src/").unwrap()..str.len()).unwrap())
> ```
>
> If the repository is checked out under a directory that itself contains `src/` (for example
> `$HOME/src/asterinas`), the first occurrence is the one in the home directory. The key becomes
> `/home/<user>` and every component lookup fails with
> `NotIncludeAllComponent("/home/<user>")` — the kernel panics right after
> "OSTD initialized. Preparing components."
>
> Using `rfind` fixes it, and keeps the existing behaviour for paths without an earlier `src/`.
>
> Reproduction: `git clone` into `~/src/asterinas`, build and boot; the kernel panics with
> `NotIncludeAllComponent`. With the patch, the same checkout boots normally (A/B tested).
