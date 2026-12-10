# Propuestas upstream para asterinas/asterinas
| 4. bind INADDR_ANY (H-15) | `patches/0004` | si (HTTP E2E con bind 0.0.0.0) | **si** — [#4461](https://github.com/asterinas/asterinas/pull/4461) - OPEN - MERGEABLE |

Dos bugs reales encontrados al integrar Rinux, con reproducción mínima y parche validado. Cada uno
va como PR independiente (no comparten código).

Base de referencia: `8c3943b217c97c05123b1af301f660cfa380e557` (2026-11-26).

> **Enviados el 2026-12-03** con autorización del propietario. Ver el estado al final del documento.

---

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

### Cómo enviarlo (requiere autorización)

```bash
gh repo fork asterinas/asterinas --clone=false
git clone https://github.com/<usuario>/asterinas
cd asterinas && git checkout -b fix/proc-exe-interpreter 8c3943b
git apply /ruta/a/patches/0002-proc-exe-interpreter.patch
git commit -am "procfs: report the interpreter in /proc/pid/exe for shebang scripts"
git push origin fix/proc-exe-interpreter
gh pr create --repo asterinas/asterinas --head <usuario>:fix/proc-exe-interpreter \
  --title "procfs: report the interpreter in /proc/pid/exe for shebang scripts" --body-file body.md
```

---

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

### Cómo enviarlo

Igual que el PR 1, con `git checkout -b fix/component-path` y el parche 0001.

---

## Estado

| PR | Parche | Validado en Rinux | Enviado |
|---|---|---|---|
| 1. `/proc/pid/exe` | `patches/0002` | sí (`readlink`, `make repro-procfs`, CI) | **sí** — [#4364](https://github.com/asterinas/asterinas/pull/4364) · OPEN · MERGEABLE |
| 2. parser de componentes | `patches/0001` | sí (A/B en rutas con `src/`) | **sí** — [#4365](https://github.com/asterinas/asterinas/pull/4365) · OPEN · MERGEABLE |

Ramas publicadas en el fork: `isma-is-dev/asterinas` → `fix/proc-exe-interpreter` (638e388),
`fix/component-path` (15408e5).
