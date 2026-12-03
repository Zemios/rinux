`/proc/<pid>/exe` currently resolves to the path passed to `execve(2)`, not to the ELF image
actually loaded. For a shebang script those differ: Linux reports the interpreter (`/bin/sh`),
Asterinas reports the script.

This is observable and breaks real software. BusyBox dispatches applets by re-executing
`/proc/self/exe`; with this bug, an applet launch re-runs the script the shell was started with,
producing an endless chain of init processes.

Reproduction (initramfs whose `/init` is a shell script):

```sh
mount -t proc proc /proc
readlink /proc/self/exe
```

- Expected: the interpreter (`/bin/sh`, or `/bin/busybox` for BusyBox)
- Actual: `/init`

With the patch the same image reports `/bin/busybox` and a BusyBox `sleep` launched from the init
script completes normally.

The fix records the loaded ELF instead of the requested path. Two call sites need it:
`process/execve.rs` (normal exec) and `process/process/init_proc.rs` (the init process is created
before the shebang is resolved, so the program must be resolved first).

Tested: QEMU/KVM boot, 15/15 differential conformance checks against Linux, and
`readlink /proc/self/exe` returning the interpreter.
