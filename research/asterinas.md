# Auditoria tecnica: Asterinas OS (candidato base para Rinux)

Fuente: clon shallow git clone --depth 1 https://github.com/asterinas/asterinas (commit 8c3943b, 2026-11-30). Evidencia = ruta/comando. Lo no verificado se marca UNVERIFIED.

## 1. Hechos verificados

| Dato | Valor | Evidencia |
|---|---|---|
| Licencia | MPL-2.0 | LICENSE-MPL, COPYRIGHT |
| Version | 0.19.0 | VERSION |
| Creado | 2022-05-17 | GitHub API created_at |
| Ultimo commit | 2026-11-30 Add LoongArch FPU and SIMD support | git log -1 |
| Commits ultimos 90d | ~492 | API /commits?since=... Link header page=492 |
| Contribuidores | ~125 (con anon) | API /contributors?per_page=1&anon=1 Link page=125 |
| Estrellas | 5141 | GitHub API stargazers_count |
| Issues abiertos | 421 | GitHub API open_issues_count |
| Forks | 437 | GitHub API forks_count |
| Tamano | 20298 KB | GitHub API size |
| Lenguaje | Rust | GitHub API language |

## 2. Arquitectura (del codigo)

Directorios top-level y LOC Rust (contando *.rs):

| Dir | .rs | LOC | unsafe (lineas con unsafe) | Proposito |
|---|---|---|---|---|
| kernel/ | 1176 | 182438 | 37 | Kernel seguro (syscalls, VFS, red, drivers) |
| ostd/ | 302 | 48187 | 1515 | Framework OS: unico crate con unsafe (framekernel) |
| osdk/ | 66 | 9226 | 9 | CLI cargo-osdk build/run/test |
| test/ | 24 | 3399 | 2 | Initramfs, tests de regresion/conformidad |
| tools/ | 8 | 2305 | 1 | Scripts de formato, Docker, bench |
| distro/ | 0 | 0 | 0 | Configuracion Asterinas NixOS |
| book/ | md | - | - | Documentacion mdBook |

Evidencia: find ... -name *.rs | xargs wc -l; grep -rn unsafe --include=*.rs. Nota: el conteo de unsafe es sintactico por linea, no criticidad auditada. Diseno framekernel confirmado en ostd/README.md y AGENTS.md: kernel en Rust seguro, unsafe confinado a OSTD.

## 3. Estado real por funcionalidad

| Funcionalidad | Estado | Evidencia |
|---|---|---|
| SMP / varias CPUs | IMPLEMENTADO | Makefile SMP ?= 1; kernel/core/src/sched/sched_class/mod.rs init_on_each_cpu; cgroup cpuset |
| x86-64 | IMPLEMENTADO (Tier 1) | README.md tabla; .github/workflows/test_x86.yml |
| AArch64 | IMPLEMENTADO (Tier 2) | ostd/src/arch/arm, kernel/core/src/arch/arm, syscall/arch/arm.rs; test_aarch64.yml |
| RISC-V 64 | IMPLEMENTADO (Tier 2) | ostd/src/arch/riscv, test_riscv.yml |
| LoongArch 64 | IMPLEMENTADO (Tier 3) | ostd/src/arch/loongarch, test_loongarch.yml |
| Scheduler | IMPLEMENTADO (CFS-like + RT) | kernel/core/src/sched/sched_class/{fair,real_time,idle,stop}.rs; preemptivo en ostd/src/task/scheduler |
| ELF loader + ABI Linux | IMPLEMENTADO | kernel/core/src/process/program_loader/elf/{load_elf,relocate}.rs; 245 entradas SYS_ en syscall/arch/x86.rs |
| Enlazado dinamico glibc | NO VERIFICADO | no se encontro PT_INTERP/ld-linux en codigo; README afirma compatibilidad ABI, no confirmado a nivel fuente |
| BusyBox | IMPLEMENTADO (documentado) | book/src/distro/popular-applications/.../README.md lista busybox |
| LTP / conformidad | IMPLEMENTADO en CI | .github/workflows/test_x86.yml suite ltp, gvisor, kselftest + xfstests/pjdfstest |
| Senales | IMPLEMENTADO | rt_sigaction.rs, rt_sigprocmask.rs, sigaltstack.rs, signalfd.rs |
| futex | IMPLEMENTADO | futex.rs, set_robust_list.rs |
| epoll | IMPLEMENTADO | epoll.rs (epoll_create1, epoll_ctl, epoll_wait) |
| io_uring | AUSENTE | solo referencias en anon_inodefs.rs/fuse; sin syscall io_uring |
| /proc /sys | IMPLEMENTADO | kernel/core/src/fs/fs_impls/{procfs,sysfs} |
| ext2 | IMPLEMENTADO | fs_impls/ext2; docs syscall coverage |
| tmpfs | IMPLEMENTADO | fs_impls/tmpfs (docs solo listan ramfs; fuente muestra tmpfs) |
| overlayfs | IMPLEMENTADO | fs_impls/overlayfs |
| virtio blk/net/console/input/vsock | IMPLEMENTADO | kernel/core/comps/virtio/src/device/{block,console,input,network,socket} |
| virtio gpu | AUSENTE | no hay device/gpu; DRM via comps/{drm,simpledrm} (no virtio-gpu) |
| NVMe | IMPLEMENTADO | kernel/core/comps/nvme |
| PCIe | IMPLEMENTADO | kernel/core/comps/pci (caps, archs) |
| USB | AUSENTE | sin directorio/driver USB (solo menciones textuales) |
| Red | IMPLEMENTADO (smoltcp fork) | Cargo.toml: smoltcp = { git = .../asterinas/smoltcp }; TCP/UDP IPv4 + unix sockets |
| Namespaces/cgroups | IMPLEMENTADO (parcial) | unshare.rs, setns.rs; fs_impls/cgroupfs; controladores cpu/cpuset |
| KVM guest | IMPLEMENTADO (guest) | arranque QEMU/KVM; feature cvm_guest (TDX) en OSDK.toml |
| eBPF | AUSENTE | 0 ocurrencias ebpf en el repo |

## 4. Requisitos de build y arranque

- Toolchain: rust-toolchain.toml -> nightly-2026-11-16, componentes rust-src, rustc-dev, llvm-tools-preview; targets x86_64, riscv64, loongarch64, aarch64.
- Entorno: Docker asterinas/dev:0.19.0-... (devcontainer disponible); Nix alternativo.
- QEMU: via OSDK; MEM ?= 8G; SMP ?= 1; KVM opcional.
- Arranque: make kernel then make run_kernel (initramfs + QEMU). NixOS: make nixos / make run_nixos.
- Make targets existentes: kernel, run_kernel, nixos, run_nixos, iso, run_iso, test, ktest, docs, format, check, clean, gdb_server, profile_server, initramfs, rootfs, install_osdk.
- Conformidad: AUTO_TEST=conformance con CONFORMANCE_TEST_SUITE=ltp|gvisor|kselftest|xfstests|pjdfstest.

## 5. Limitaciones (verificadas)

- Solo plataformas 64-bit (README: modern, 64-bit platforms only); no compat 32-bit.
- No carga modulos del kernel Linux (book/.../linux-compatibility/README.md).
- Syscalls no soportadas: IPC System V (msg/shm parcial), io_uring, mlock, swap, kexec, etc. (tabla docs).
- Sin USB, sin virtio-gpu, sin eBPF, sin io_uring.
- Arquitecturas Tier 2/3 con cobertura CI limitada.
- Default SMP=1; multi-CPU configurable pero no por defecto.
- Listado de FS en docs (Devfs, Devpts, Ext2, Procfs, Ramfs) queda por detras del codigo (tmpfs, overlayfs, cgroupfs, exfat, virtiofs, configfs existen).

## 6. Gobernanza y riesgo

- Mantenedor raiz: @tatetian (CODEOWNERS * @tatetian).
- Copyright: Ant Group 2023-2024 (.licenserc.yaml); institucion/financiacion mas alla del copyright = UNVERIFIED.
- Proyecto con ambicion de produccion (production-grade Linux alternative), 4 anos, 0.19.0, distribucion Asterinas NixOS experimental.
- Bus factor: concentrado en un mantenedor raiz; mitigado por ~125 contribuidores y CI multi-arquitectura.

## 7. Implicaciones para adoptarlo como base de Rinux

- Aporta: arquitectura framekernel con unsafe aislado, ABI Linux compatible, Rust toolchain moderna, OSDK, multi-arch, drivers virtio/NVMe/PCIe, FS multiples.
- Coste: licencia MPL-2.0 (copyleft debil a nivel archivo), dependencia de OSTD y de smoltcp fork, complejidad alta, API Linux impuesta.
- Encaje: util si Rinux quiere compatibilidad Linux y arranque rapido; peor si quiere diseno propio o licencia mas permisiva.

## 8. Cinco riesgos principales

1. Bus factor / gobernanza concentrada en @tatetian; continuidad dependiente de Ant Group (UNVERIFIED mas alla del copyright).
2. Licencia MPL-2.0: obligaciones de compartir cambios en archivos cubiertos; revisar compatibilidad con objetivos del proyecto.
3. Dependencia de smoltcp fork y de OSTD: acoplamiento a APIs externas no estandar; upgrades costosos.
4. Divergencia docs vs codigo (FS, syscalls): riesgo de asumir funcionalidades no realmente maduras.
5. Cobertura real multi-arch Tier 2/3 y ausencia de USB/io_uring/eBPF/virtio-gpu: limita casos de uso de escritorio/embebido.
