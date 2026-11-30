# ARCHITECTURE

> Vigente desde ADR-0001 (2026-11-30). Cambiar esto requiere un ADR nuevo.

## 1. Vista de capas

```
+-------------------------------------------------------------+
| Aplicaciones (Firefox, VS Code, git, contenedores...)        |  objetivo, no promesa
+-------------------------------------------------------------+
| Espacio de usuario GNU/Linux: glibc/musl, coreutils, systemd |  reutilizado
+-------------------------------------------------------------+
| ABI Linux (syscalls, /proc, /sys, ELF, vDSO, futex, señales) |  heredada de la base
+-------------------------------------------------------------+
| Kernel Rinux = base Asterinas (framekernel, Rust)            |  vendorizado + parches
|   kernel/  : lógica (syscalls, VFS, red, drivers)            |
|   ostd/    : UNICA capa con unsafe (MMU, IRQ, task, sync)    |
+-------------------------------------------------------------+
| Hardware: x86-64 (Tier 1), AArch64/RISC-V (posterior)        |
+-------------------------------------------------------------+
```

## 2. Principio rector: framekernel

El `unsafe` se concentra en `ostd`. Sobre él, todo el kernel es Rust seguro. Esto es una ventaja
verificable (medida en `research/asterinas.md`: ~1515 ocurrencias de `unsafe` en `ostd/` frente a
37 en `kernel/` de 182 k LOC) y una obligación: **no introducimos `unsafe` en capas altas**.

## 3. Propiedad del código (qué es de Rinux)

| Capa | Origen | Política |
|---|---|---|
| `kernel/base/` | Asterinas (MPL-2.0) | vendorizado por commit; parches mínimos en `patches/` |
| `patches/` | Rinux | cada parche con su test y su motivo |
| `kernel/` (propio) | Rinux | módulos nuevos en Rust seguro |
| `userspace/` | Rinux + GNU | init propio, utilidades, servicios |
| `distribution/` | Rinux | imagen, actualizaciones atómicas, rollback |
| `boot/` | Rinux | GRUB serie, initramfs propio |
| `compatibility/` | Rinux | shims y pruebas diferenciales |

## 4. Arranque (estado actual, verificado)

UEFI/OVMF → GRUB (multiboot2, consola serie) → kernel ELF → initramfs propio (/init) → PID 1.

Decisiones tomadas y su motivo:
- **multiboot2 + GRUB**, no `-kernel`: QEMU solo implementa multiboot v1 (falta 32-bit ELF). Ver H-01.
- **`earlycon` obligatorio** para ver la salida temprana; sin él parece colgado. Ver H-07.
- **PVH descartado por ahora** en x86: arranca pero no inicializa consola (H-02).
- **initramfs propio con busybox estático**, sin Nix ni Docker: elimina dependencias frágiles.

## 5. Compatibilidad (contrato por niveles)

| Nivel | Qué garantiza | Estado |
|---|---|---|
| L0 | Binarios estáticos musl simples (true, ls, busybox) | en progreso (busybox ya corre) |
| L1 | Enlazado dinámico glibc | no verificado |
| L2 | Pthreads/futex/señales reales | no verificado |
| L3 | Navegador (namespaces, seccomp, io_uring, DRM) | fuera de alcance inicial |
| L4 | Contenedores (cgroups v2, overlayfs, netlink) | fuera de alcance inicial |

No se afirma ningún nivel sin test en `COMPATIBILITY.md`.

## 6. Lo que NO hacemos

- No reimplementamos drivers ya resueltos sin motivo medible.
- No prometemos hardware físico arbitrario.
- No mezclamos código GPL-2.0-only del kernel Linux en nuestro binario.
- No usamos Rust "por el porcentaje": el criterio es la garantía técnica (ver AGENTS.md).
