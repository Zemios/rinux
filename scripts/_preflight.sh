#!/usr/bin/env bash
set -uo pipefail
echo "== kvm =="
ls -l /dev/kvm 2>&1 || true
[ -r /dev/kvm ] && [ -w /dev/kvm ] && echo "kvm: RW OK" || echo "kvm: NOT AVAILABLE"
echo "== cpu flags (vmx/svm) =="
grep -o -m1 -E 'svm|vmx' /proc/cpuinfo | head -1 || echo "no svm/vmx"
echo "== qemu =="
which qemu-system-x86_64 && qemu-system-x86_64 --version | head -1
echo "== ovmf =="
ls /usr/share/OVMF/ 2>/dev/null | head -5
echo "== rust nightly =="
rustup toolchain list
cargo +nightly --version 2>&1 | head -1
echo "== git remote reachability =="
git ls-remote --heads https://github.com/asterinas/asterinas 2>&1 | head -2
