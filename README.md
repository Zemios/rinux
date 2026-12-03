# Rinux

**A next-generation operating system written in Rust, designed to run the Linux ecosystem.**

Rinux is not a teaching kernel, a demo, or a distribution skin. It is an attempt to build a real
operating system — one that can eventually be used as a daily driver and as a server — by taking
the parts of the Linux ecosystem that are already solved and spending the effort where modern
engineering can actually make a difference: memory safety, fault isolation, observability,
atomic updates and long-term maintainability.

> **Status: early, but real.** Rinux boots in QEMU, hands control to an initramfs, and runs a
> BusyBox shell. Everything below is verified by executing it, not by reading a roadmap.

---

## Status at a glance

| | |
|---|---|
| Phase | 1 — reproducible base |
| Boot | ✅ verified in QEMU (KVM, UEFI/OVMF), 3/3 consecutive runs |
| Kernel base | [Asterinas](https://github.com/asterinas/asterinas) (MPL-2.0), vendored by commit |
| Architecture | *framekernel*: `unsafe` confined to a single layer (`ostd`), everything above is safe Rust |
| Linux ABI | inherited from the base: 245 syscalls on x86-64, ELF loader, signals, futex, `/proc` |
| Drivers | virtio (block, net, console, input, vsock), NVMe, PCIe — all in Rust |
| Test harness | own QEMU boot harness with a real pass/fail marker (no manual eyeballing) |
| Userspace | BusyBox ash on a custom initramfs (static) |
| Persistent storage, networking, LTP | **not yet validated** |

If a feature is not listed as verified, assume it is not.

---

## Why another operating system?

Linux is extraordinary, but it carries five decades of decisions that cannot be undone in place:
a monolithic kernel with a C ABI designed for a different era, drivers that can take down the whole
machine, an internal ABI that changes under your feet, and a development model where a single
subsystem maintainer decides whether a 200-line Rust driver is allowed to exist.

Writing a kernel from scratch is not the answer either — the value is in the **drivers**, and
nobody is going to rewrite tens of millions of lines of hardware enablement from zero.

Rinux takes the third road:

1. **Reuse what is genuinely solved.** A Rust kernel that already implements the Linux syscall ABI
   and real drivers. No clean-room fantasy.
2. **Own what differentiates.** Init, services, distribution, updates, observability, security
   policy — all of it in our own crates, on top of a kernel we consume but do not depend on blindly.
3. **Make safety structural.** Rust is not a marketing word here: the design puts every `unsafe`
   block in one audited layer and forbids it everywhere else.

---

## Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│  Applications (Firefox, VS Code, git, containers …)   ← long-term goal│
├──────────────────────────────────────────────────────────────────────┤
│  GNU/Linux userspace: glibc/musl, coreutils, systemd   ← reused      │
├──────────────────────────────────────────────────────────────────────┤
│  Linux ABI: syscalls, ELF, vDSO, /proc, /sys, futex, signals         │
├──────────────────────────────────────────────────────────────────────┤
│  Rinux kernel  =  base kernel (Rust, framekernel) + our patches      │
│    kernel/  : safe Rust — syscalls, VFS, networking, drivers        │
│    ostd/    : the only layer allowed to contain `unsafe`            │
├──────────────────────────────────────────────────────────────────────┤
│  Hardware: x86-64 (Tier 1) · AArch64 / RISC-V (later)                │
└──────────────────────────────────────────────────────────────────────┘
```

**The framekernel idea.** A measured fact from the base (see `research/asterinas.md`): about
1,500 `unsafe` occurrences in `ostd/` versus 37 across 182k lines in `kernel/`. That ratio is the
whole argument: the unsafe surface is small enough to audit, and it is not allowed to grow.

**Ownership.** The kernel base is consumed as a pinned dependency with a patch set. Everything that
makes Rinux *Rinux* — init system, service supervision, atomic updates with rollback, security
policy, tooling — lives in our own modules and does not fork the kernel unless there is a measured
reason.

### Boot path (as implemented)

```
UEFI (OVMF) → GRUB 2 (multiboot2, serial console) → kernel ELF
            → ostd init (frame allocator, page tables, x2APIC, IOAPIC, ACPI, TSC)
            → component init (bootstrap / kthread / process)
            → PID 1 runs /init from the initramfs → BusyBox ash
```

Choices and why (all of them came from failed attempts, documented in
`research/hallazgos-base-asterinas.md`):

- **GRUB + multiboot2, not `qemu -kernel`**: QEMU only implements Multiboot v1, which requires a
  32-bit ELF. A 64-bit kernel simply cannot be loaded that way.
- **`earlycon` is mandatory**: without it there is no serial output until very late and the kernel
  *looks* hung. It is not — GDB showed it sitting in `x86_64::instructions::hlt`.
- **PVH is rejected for now**: it boots and reaches the idle loop, but never initialises a console
  on x86. Documented, not hidden.
- **Our own initramfs with static BusyBox**: no Nix, no Docker, no fragile dev container required to
  reproduce a boot.

---

## Quick start

Requirements: Linux x86-64 (WSL2 works), KVM access, ~10 GB of disk, internet for the first setup.

```bash
git clone https://github.com/Zemios/rinux.git
cd rinux
make setup     # installs toolchain, QEMU, OVMF, clones the base, builds cargo-osdk
make doctor    # verifies the environment and fails loudly if something is missing
make build     # builds the kernel + initramfs + bootable ISO
make boot      # boots in QEMU and requires RINUX_BOOT_COMPLETE on the serial console
```

`make boot` does not open a window and does not ask you to look at a screenshot: it captures the
serial log, waits for the marker, and exits with `RESULTADO: PASS` or `FAIL`. That is the project's
definition of "it boots".

> **Note:** the base kernel must live in a path that does **not** contain `src/` (see
> *Known issues*). `make setup` handles this automatically.

---

## Repository layout

```
kernel/          our side of the kernel (safe Rust) — empty until phase 2, see its README
boot/            GRUB config, initramfs, boot path
scripts/         setup, doctor, build, run, ISO, unsafe audit, QEMU boot harness
documentation/   ADRs, incident log, design notes
research/        investigations with sources, evidence and rejected approaches
tests/           evidence excerpts (raw QEMU logs are git-ignored)
```

New top-level directories appear only when a component actually needs one. Empty scaffolding is
how projects pretend to have architecture without having any.

Project-wide rules for humans and AI agents live in [`AGENTS.md`](AGENTS.md).
The current, verifiable state lives in [`PROJECT_STATE.md`](PROJECT_STATE.md).

---

## Engineering principles

1. **No simulated progress.** A feature is "done" only with executed evidence. Compiling is not
   working. A README is not a test.
2. **`unsafe` is a loan, not a currency.** Every block carries a `// SAFETY:` comment stating the
   invariants the caller must uphold, stays as small as possible, and is audited by
   `scripts/unsafe-audit.sh`. Grouping blocks to game the metric is forbidden.
3. **Performance is measured, never assumed.** Rust is not automatically faster than C. Every claim
   needs a reproducible benchmark with the methodology published.
4. **Failures are recorded, not hidden.** Every rejected approach is written down with its root
   cause, so the next engineer does not repeat it.
5. **Licenses are engineering constraints.** Translating C to Rust does not remove GPL
   obligations. No GPL-2.0-only kernel code is linked into our binary.

---

## Compatibility levels

We publish what we can prove, tier by tier:

| Level | What it means | Status |
|---|---|---|
| **L0** | Static binaries (`musl`/`busybox`), basic syscalls | partial — BusyBox ash runs |
| **L1** | Dynamic linking against glibc | not tested |
| **L2** | Real threads, futex, signals, `clone` | not tested |
| **L3** | A browser (namespaces, seccomp, io_uring, DRM) | out of scope for now |
| **L4** | Containers (cgroups v2, overlayfs, netlink) | out of scope for now |

The detailed, evidence-backed table is in [`COMPATIBILITY.md`](COMPATIBILITY.md).

---

## Roadmap

| Phase | Goal | Status |
|---|---|---|
| 0 | Research, environment, architecture decision | ✅ done |
| 1 | Reproducible base: build + verified boot | ✅ done (3/3 PASS) |
| 2 | Vendor the base, own the patch set, stable init | in progress |
| 3 | Measured Linux conformance (LTP, gVisor, differential tests) | next |
| 4 | Minimal usable system: own init, services, atomic updates, rollback | planned |
| 5 | Desktop and physical hardware | long-term |

Full detail with acceptance criteria: [`ROADMAP.md`](ROADMAP.md).

---

## Research and decisions

Architecture is decided in dated, immutable records — not in chat threads:

- [ADR-0001 — Choice of technical base](documentation/adr/0001-base-tecnica.md): a weighted
  comparison of four strategies (incremental Linux migration, clean-room reimplementation, reusing
  an existing Rust kernel, hybrid). Strategy **D** wins with 177/245 points against 171 for pure
  reuse and 129 for incremental migration. The deciding factor is not the language, it is drivers.
- [`research/`](research/): the Asterinas audit (license, LOC, `unsafe` density, syscall count,
  governance), the Rust OS landscape (17 projects + 5 extras, with live GitHub metrics), the Linux
  ABI surface (385 syscalls, a Pareto set of 47 that covers real programs), and the evaluation of
  Google's `migrate-to-rust` agent skill.

---

## Known issues

- **PID 1 restarts in a loop.** The kernel respawns init after it exits; `/proc`, `/sys` and
  `/dev` mounts are not validated yet. This is the immediate next task.
- **`rseq` (syscall 334) is unimplemented** in the base — glibc-based binaries log a warning.
- **Base path must not contain `src/`.** The base kernel's component parser splits paths on the
  first `src/` occurrence; a checkout in `~/src/asterinas` makes every component lookup fail with
  `NotIncludeAllComponent("/home/<user>")`. Fixed by cloning elsewhere; the two-line fix is
  documented and queued as our first patch.
- **Hardware support is virtual-only today.** Do not expect Rinux on your laptop.

A full incident log, including a data-loss incident in the development environment and its
corrective actions, lives in [`documentation/incidents/`](documentation/incidents/).

---

## License

**Rinux is licensed under the Mozilla Public License 2.0** (see [`LICENSE`](LICENSE)). The kernel
base it builds on is MPL-2.0 as well, so the model is consistent: file-level copyleft. Improve the
kernel and your changes come back; build a product on top and your own files can stay yours.

The rationale, the alternatives that were rejected and — importantly — the **reuse policy** are in
[ADR-0002](documentation/adr/0002-licencia.md). The short version:

- Linux kernel code: **UAPI only** (syscall numbers, struct layouts, constants). Never its
  implementation. GPL-2.0-only code is never linked into our binary.
- Vendored base files keep their original headers; we do not rewrite other people's copyright.
- When in doubt, we reimplement from the specification and record where each fact came from.

---

## Name

"Rinux" is a working name. It implies no affiliation with the Linux Foundation, Linus Torvalds, or
any existing project. Linux is a registered trademark of Linus Torvalds.

---

## Acknowledgements

Rinux stands on the shoulders of [Asterinas](https://github.com/asterinas/asterinas), whose
framekernel design and Linux ABI implementation make this project possible today instead of in a
decade; of the Rust project; and of the many people who wrote down why their kernel design failed so
the rest of us would not have to repeat it.
