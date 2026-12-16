# Rinux

**A next-generation operating system written in Rust, designed to run the Linux ecosystem.**

Rinux is not a teaching kernel, a demo, or a distribution skin. It is an attempt to build a real
operating system — one that can eventually be used as a daily driver and as a server — by taking
the parts of the Linux ecosystem that are already solved and spending the effort where modern
engineering can actually make a difference: memory safety, fault isolation, observability,
atomic updates and long-term maintainability.

> **Status: early, but real.** On x86-64, the same static test binary passed
> 42 cases on a Linux host and on Rinux in QEMU. The guest also ran Git and
> Python with glibc. CPython's stock HTTP server answered two requests from
> the host. [Evidence and limits](tests/evidence/README.md).

---

## Status at a glance

| Area | Measured on 2026-12-16 unless noted |
|---|---|
| Boot | QEMU TCG, UEFI/OVMF, 1 vCPU and 2 GiB. Four mounts and 12 ordered PID 1 heartbeats over 60 guest seconds |
| Kernel | [Asterinas](https://github.com/asterinas/asterinas) `8c3943b` and Linux vDSO `8af5717`, [pinned with eight local patches](kernel/base.lock) |
| ABI | [42 cases](tests/conformance/cases.txt), including 20 direct x86-64 syscall tests, with no failures or skips in either run. Not a syscall coverage percentage |
| Userspace | Static BusyBox and dynamic GNU true, echo and dash. Git and CPython [round-trip a JSON object](tests/evidence/git-python-2026-12-16.txt) in a real local repository |
| Network | One modern virtio-net device. Netlink duplicate and new IPv4 address, TCP loopback and two HTTP 200s each from a socket probe and the unmodified CPython HTTP server |
| IPv4 configuration | BusyBox changes an existing IPv4 address and netmask. The guest binds to the new address. Bringing a link up or down is not implemented |
| Storage | [Tested ext2](tests/evidence/storage-2026-12-16.txt) on a disposable virtio disk, write and read back after a second boot |
| Not established | Physical hardware, journal or crash recovery, full Linux compatibility, LTP, gVisor, multi-interface binding or Internet access |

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

Use a Debian or Ubuntu x86-64 Linux host. KVM is optional. Allow about 20 GiB
for a clean toolchain and build. Review `scripts/setup.sh` first. It installs
system packages via sudo, installs Rust and prepares two external checkouts
(defaults `~/asterinas` and `~/linux_vdso`). Use fresh locations, not worktrees
with local changes.

```bash
git clone --branch feat/conformidad-reproducible https://github.com/Zemios/rinux.git
cd rinux
make setup
make verify
```

`make verify` runs the environment, pin, clock, build, boot and stability checks
in `make ci`, then the runner tests and seven QEMU probes in `make verify-guest`.
It stops on failure. On a slow software emulator, use
`RINUX_ACCEL=tcg RINUX_TIMEOUT=900 make verify`. The HTTP check forwards only
`127.0.0.1:18000` to the guest. Change the host port with `RINUX_HTTP_PORT`.

For the [full set of project checks](documentation/goals/evolucion-rinux.md),
run [`make verify-full`](tests/evidence/verify-full-2026-12-16.txt). This adds the [interactive shell smoke](tests/evidence/shell-2026-12-16.txt),
a [virtual disk round-trip](tests/evidence/storage-2026-12-16.txt), the
[POSIX threads comparison](tests/evidence/threads-2026-12-16.txt) and
CPython's standard server. `make shell` opens the real serial console in a local
terminal. Exit QEMU with Ctrl-A, then X.

For an additional VM using CPython's stock threaded HTTP server, run
`make net-http-stdlib` after the build. Its name resolution is local only.
The [server probe](tests/kernel/net-http-stdlib/README.md) is separate from
the small socket test in `make verify`.

To run the Linux reference and check the runner without building a kernel,
use `make verify-host` on Linux x86-64 with Python 3, GCC, static libc and curl.
It explicitly **skips Rinux**. For individual steps, `make build` creates the
kernel and initramfs, `make image` produces the ISO, `make boot` checks the boot
marker and `make stability` checks the longer PID 1 contract on that image.
`make state` lists local traces. See the [reproduction notes](tests/evidence/README.md)
for tool versions, logs and the `make repro-ifconfig` regression.

---

## Repository layout

```
kernel/          dependency lock and local patch policy
patches/         eight ordered changes applied to the external checkout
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
| **L1** | Dynamic linking against glibc | five executable smoke tests passed |
| **L2** | Threads, futex, signals, `clone` | signal and process cases, mutex, condition and monotonic timeout tested. Not complete thread support |
| **L3** | A browser (namespaces, seccomp, io_uring, DRM) | out of scope for now |
| **L4** | Containers (cgroups v2, overlayfs, netlink) | out of scope for now |

The detailed, evidence-backed table is in [`COMPATIBILITY.md`](COMPATIBILITY.md).

---

## Roadmap

| Phase | Goal | Status |
|---|---|---|
| 0 | Research, environment, architecture decision | Owner ratification and compatibility policy pending |
| 1 | Reproducible base: build + verified boot | KVM history and a new TCG verification. Performance baseline pending |
| 2 | Vendor the base, own the patch set, stable init | in progress |
| 3 | Measured Linux conformance (LTP, gVisor, differential tests) | 42 differential cases. LTP and gVisor pending |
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

- `rseq` (syscall 334) is unimplemented. The glibc smoke tests tolerate this.
- IPv4 configuration currently replaces one existing CIDR per interface.
  Adding and removing addresses and changing link flags remain out of scope.
- Wildcard binding is verified on one preferred interface, not every interface.
  The standard server test uses file-based name resolution, not external DNS.
- All new runs used virtual hardware. No bare-metal validation is implied.

### Local patch set

| Patch | Scope |
|---|---|
| [0001](patches/0001-component-path.patch) | Resolve component names even when a checkout path includes `src/` |
| [0002](patches/0002-proc-exe-interpreter.patch) | Report the script interpreter in procfs, avoiding a BusyBox re-exec loop |
| [0003](patches/0003-netlink-newaddr-ack.patch) | Return a netlink response on duplicate and new IPv4 addresses |
| [0004](patches/0004-wildcard-bind.patch) | Accept inbound TCP on the selected interface for `0.0.0.0` |
| [0005](patches/0005-tsc-coeff-window.patch) | Bound the TSC conversion window to its multiplication budget; this does not calibrate the clock |
| [0006](patches/0006-ifconfig-ipv4-ioctls.patch) | Configure an existing IPv4 CIDR via ioctl with CAP_NET_ADMIN |
| [0007](patches/0007-bind-current-ipv4.patch) | Check the current IPv4 address when binding a socket |
| [0008](patches/0008-ext2-preserve-readonly-atime.patch) | Do not dirty ext2 access times while reading a read-only filesystem |

[Upstream status](documentation/upstream/README.md) is tracked separately.
A local fix or an open pull request does not imply an upstream merge.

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
