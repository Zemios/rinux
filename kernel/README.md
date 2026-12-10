# kernel/

Rinux's side of the kernel: the pinned base, our patches, and (later) modules of our own.

## The base is a dependency, not a fork

The kernel is consumed as a **pinned commit** declared in [`base.lock`](base.lock) plus a small,
ordered patch set in [`../patches/`](../patches/). It is never followed on `main`, and it is never
copied into this repository: a fork you cannot rebase is a fork you cannot maintain.

```bash
scripts/base.sh fetch     # clone the base at the locked commit (and the vDSO it needs)
scripts/base.sh apply     # apply patches/*.patch in order
scripts/base.sh status    # pinned commit, real commit, dirty files, patch state
scripts/base.sh revert    # go back to a pristine base
```

`make setup` runs `fetch` and `apply` automatically, so a fresh clone builds without manual steps.

## Patch rules

A patch is accepted only if it:

1. **Fixes something measurable.** No speculative refactors.
2. **Applies cleanly** to the locked commit (`git apply --check`).
3. **Compiles and boots**; the boot marker still passes.
4. **Carries a test or a reproduction** in its description, so a future rebase can tell whether the
   bug is fixed upstream.
5. **Is reported upstream** when it is a genuine base bug, not a Rinux preference.

## Current patch set

| Patch | Purpose | Status |
|---|---|---|
| `0001-component-path.patch` | Fixes component path parsing when the checkout path itself contains `src/` | validated (A/B boot test) |
| `0002-proc-exe-interpreter.patch` | `/proc/pid/exe` must report the ELF actually loaded (the interpreter for shebang scripts), not the script path | validated (BusyBox applet dispatch; `make repro-procfs` passes) |
| `patches/0003-netlink-newaddr-ack.patch` | netlink: ACK con pid correcto (sin cuelgue) y handler RTM_NEWADDR/NEWLINK IPv4 | validado (repro netlink-newaddr PASS) |
| `patches/0004-wildcard-bind.patch` | INADDR_ANY binds work (lookup, listener matching, smoltcp listen endpoint) | validado (HTTP E2E con bind 0.0.0.0) |
