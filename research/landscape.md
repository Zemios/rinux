# Paisaje de SO (Rust y compatibles Linux) — Rinux Fase 0

Fecha: 2026-11-30. Fuente: GitHub API vía `gh` (cuenta isma-is-dev, rate limit 5000). Métricas verificadas con `gh api repos/...` y `stats/commit_activity`. Proyectos sin repo GitHub (Fuchsia) marcados UNVERIFIED.

## Tabla comparativa

| Proyecto | Repo (GitHub) | Licencia | Lenguajes (top) | Último commit | Commits 90d | ★ | Issues | Tipo/Arq | Rust en kernel | Compat. bin. Linux | Producción | Reuso para Rinux |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Linux kernel | torvalds/linux | GPL-2.0 WITH Linux-syscall-note | C 1.48GB, Rust 7.26MB, Asm 9.59MB | 2026-11-29 | 15306 | 257271 | 3* | Monolítico | Parcial (RFL) | N/A (es Linux) | Ubicua | Referencia; código GPL no copiable |
| Rust for Linux | Rust-for-Linux/linux (rust-next) | GPL-2.0 WITH Linux-syscall-note | = Linux (fork) | 2026-11-29 | ~25927 | 4430 | 299 | Rama de dev. sobre Linux | Sí (drivers/bindings) | N/A | No (rama dev) | Bindings Rust↔kernel, ejemplos drivers; GPL |
| Asterinas | asterinas/asterinas | MPL-2.0 | Rust 9.32MB, C 1.09MB | 2026-11-30 | 357 | 5141 | 421 | Framekernel | 100% Rust (safe) | Sí (210-240 syscalls, NixOS exp.) | Experimental | Alto: kernel Rust completo, Virtio/NVMe/USB, VFS; verificar MPL |
| Redox OS | redox-os/redox | MIT | Rust 355KB, C 40KB (build sys) | 2026-11-30 | 349 | 16769 | 183 | Microkernel (SO completo) | Sí (kernel Rust) | No (source compat relibc) | No (experimental) | Arq microkernel, relibc, drivers; MIT libre |
| Theseus OS | theseus-os/Theseus | MIT | Rust 4.29MB | 2024-09-22 | 0 | 3232 | 70 | Monolítico intralingual | 100% Rust | No | No (investigación) | Ideas gestión estado; código MIT |
| Tock OS | tock/tock | MIT OR Apache-2.0 | Rust 15.05MB | 2026-11-30 | 567 | 6520 | 222 | Embebido (Cortex-M/RV) | 100% Rust | No | Sí (Google Titan, automotive, space) | Drivers embebidos, HAL, seguridad |
| Hubris | oxidecomputer/hubris | MPL-2.0 | Rust 6.11MB | 2026-11-20 | 75 | 3665 | 362 | Microkernel (MCU) | 100% Rust | No | Sí (Oxide SP en racks) | Tareas estáticas, IPC, drivers |
| seL4 | seL4/seL4 | GPL-2.0 (kernel)/BSD (user) | C 2.73MB | 2026-11-29 | 98 | 5940 | 233 | Microkernel verificado | No (C) | No | Sí (satélites, coches, aviones) | Diseño caps/IPC, verificación |
| FreeBSD | freebsd/freebsd-src | BSD-2-Clause | C 691MB, C++ 268MB | 2026-11-30 | 2928 | 9500 | 257 | Monolítico Unix-like | No | Parcial (Linuxulator) | Sí (amplio) | Drivers, stack red, ZFS; BSD-2 |
| Fuchsia/Zircon | googlesource (no GitHub) | BSD-3/Apache (UNVERIFIED) | C++ kernel + Rust userspace | UNVERIFIED | UNVERIFIED | UNVERIFIED | UNVERIFIED | Microkernel (Zircon) | No (C++); Starnix Rust | Sí (Starnix, unmodified ELF) | Sí (Nest Hub) | Referencia capa compat Linux en Rust |
| SerenityOS | SerenityOS/serenity | BSD-2-Clause | C++ 48.9MB, C 0.42MB | 2026-11-30 | 721 | 34055 | 750 | Monolítico Unix-like | No | Parcial (POSIX) | No (hobby) | Inspiración; no código Rust |
| Haiku | haiku/haiku | MIT (+excep. GPL) | C++ 75MB, C 58MB | 2026-11-30 | 517 | 2392 | 0** | Híbrido BeOS | No | No | Limitada | Ideas API; no Rust |
| gVisor | google/gvisor | Apache-2.0 | Go 26.6MB, C++ 6.19MB | 2026-11-30 | 2048 | 20165 | 1218 | LibOS userspace (sandbox) | No (Go) | Sí (Linux ABI contenedores) | Sí (GCP/K8s) | Referencia impl. Linux ABI userspace |
| Unikraft | unikraft/unikraft | BSD-3-Clause | C 7.02MB, Rust 14KB | 2026-11-26 | 28 | 3951 | 420 | Unikernel (libOS) | Mínimo | Sí (binary compat, 160+ sc) | Limitada | Arq unikernel + syscall shim; BSD-3 |
| Hermit | hermit-os/hermit-rs (archivado) | Apache-2.0 | Rust 116KB | 2026-11-29 | 35 | 1982 | 34 | Unikernel (HPC) | 100% Rust | Parcial (hermit-abi) | Limitada | Unikernel Rust, bootloaders |
| RustSBI | rustsbi/rustsbi | MIT | Rust 2.01MB | 2026-11-30 | 409 | 1355 | 102 | Firmware SBI (RISC-V) | N/A (firmware) | N/A | Sí (placas RV) | Bootloader/firmware RV en Rust |
| C2Rust | immunant/c2rust | BSD-3-Clause | Rust 4.74MB | 2026-11-21 | 108 | 4858 | 409 | Herramienta C→Rust | N/A (tool) | N/A | Herramienta | Migrar drivers C de Linux a Rust |

* Issues deshabilitadas en GitHub (Linux usa mailing list). ** Haiku usa tracker externo.

## Otros proyectos relevantes (verificados)

| Proyecto | Repo | Licencia | Lenguajes | Último commit | Commits 90d | ★ | Qué es | Reuso |
|---|---|---|---|---|---|---|---|---|
| Managarm | managarm/managarm | MIT | C++ 6.0MB, Rust 0.9MB | 2026-11-30 | 1025 | 2008 | Microkernel async I/O | Ideas async I/O; drivers NVMe/USB como ref. |
| Aero | Andy-Python-Programmer/aero | GPL-3.0 | Rust 1.17MB | 2025-04-07 | 0 | 1254 | Kernel monolítico Rust (inactivo) | Código Rust GPL-3 (restrictivo) |
| Tilck | vvaltchev/tilck | BSD-2-Clause | C | 2026-11-30 | 441 | 3142 | Kernel Linux-compatible (i686) | Ref. de compat. syscall en C |
| RedLeaf | mars-research/redleaf | UNVERIFIED (sin LICENSE) | Rust + C | 2022-05-09 | 0 | 146 | OS Rust (inactivo) | Ideas TCB mínimo |
| HermiTux | ssrg-vt/hermitux | UNVERIFIED | C (unikernel) | 2026-10-21 | 2 | 399 | Unikernel binario-compatible Linux | Ref. de binary compat |

## Compatibilidad Linux (syscalls)
- **Asterinas**: 210-240 syscalls documentados (SCML); corre Nginx/Redis/SQLite; AsterNixOS experimental.
- **Managarm**: API Linux (epoll, timerfd, signalfd, tmpfs); compatibilidad a nivel de fuente, no binarios sin modificar.
- **Unikraft**: binary compat (ELF PIE) en x86_64; 160+ syscalls; syscall shim.
- **Fuchsia (Starnix)**: unmodified Linux ELF en userspace; target Linux 5.10 LTS UAPI.
- **gVisor**: implementa Linux ABI para contenedores (runsc).
- **Redox**: source compat vía relibc; NO binarios Linux sin modificar (decisión de diseño).
- **FreeBSD**: Linuxulator (parcial).
- **SerenityOS**: POSIX parcial; no binarios Linux sin modificar.

## Drivers reales (NVMe/USB/Wi-Fi) en Rust
- **Asterinas**: Virtio Block/Net/Vsock, NVMe (0.18+), USB controllers + HID (Rust).
- **Linux/RFL**: drivers Rust en mainline (NVMe, etc.) pero mayoría C.
- **Tock/Hubris**: drivers MCU en Rust (USB, SPI, I2C) pero no NVMe/Wi-Fi de PC.
- **Managarm**: NVMe, USB 3 (XHCI), AHCI, RTL8168/Intel GbE en C++.
- **gVisor/Unikraft**: virtio en C/Go.
- **Redox**: drivers en Rust (PCIe, virtio, etc.) pero cobertura limitada.

## Usados en producción (fuente citable)
- **Tock**: SOSP'25 "Securing 10M computers" (Google Titan, OpenSK, automotive, space).
- **Hubris**: Oxide Computer service processors en producción (LLNL, Idaho National Lab).
- **seL4**: satélites (Beyond Gravity TRENTOS), coches eléctricos, aviones militares, MIT Lincoln Lab Magnetite.
- **gVisor**: Google Cloud / Kubernetes.
- **Unikraft**: cloud (limitado).
- **Linux**: ubicuo.

## Conclusión para Rinux
- Para compatibilidad Linux sin recompilar, la referencia directa es **Asterinas** (framekernel, 210-240 syscalls, Rust safe, MPL-2.0).
- **Rust for Linux** es la vía de menor riesgo si se acepta mantener kernel C y añadir Rust incrementalmente (GPL).
- **Unikraft** aporta el modelo de binary-compat (syscall shim + ELF loader) reutilizable en un unikernel.
- **Fuchsia/Starnix** demuestra una capa de compatibilidad Linux completa en Rust en userspace (referencia de diseño).
- **gVisor** aporta una implementación de Linux ABI en userspace (Go, pero diseño reutilizable).
- **Redox** prueba que un SO completo en Rust es viable, pero renuncia a binarios Linux sin modificar (source compat).
- **Tock/Hubris** son referencia de seguridad embebida en Rust, no de SO de propósito general.
- **seL4** es el estándar de verificación formal, pero es C y microkernel puro (no Linux-compat).
- **Managarm** combina microkernel + async I/O + compatibilidad Linux a nivel de API (C++).
- Licencias: Linux/RFL GPL-2.0 (copiar código obliga GPL); Asterinas/Hubris MPL-2.0 (file-level); Tock MIT/Apache; Redox MIT; Unikraft BSD-3. Decidir ADR-0002 antes de reutilizar.
- Recomendación: base en Rust puro (Asterinas-style) si el objetivo es SO Linux-compatible en Rust; o RFL si se prioriza compatibilidad total con Linux existente.

## Fuentes
- GitHub API: `gh api repos/<owner>/<repo>`, `/languages`, `/commits`, `/stats/commit_activity` (2026-11-30).
- Asterinas: USENIX ATC'25 (Peng et al.), arXiv 2506.03876, asterinas.github.io.
- Redox: doc.redox-os.org (porting strategy, developer FAQ).
- Tock: Schuermann et al., SOSP'25 ("Securing 10M computers").
- seL4: sel4.org, NDSS 2026 (MIT Lincoln Lab Magnetite), HENSOLDT/Beyond Gravity.
- Hubris: oxide.computer/blog, oxidecomputer.github.io/hubris.
- Fuchsia: fuchsia.dev (Starnix).
- Unikraft: unikraft.org/docs/concepts/compatibility.
- Managarm: managarm.org, docs.managarm.org.