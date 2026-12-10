# TASKS — backlog priorizado

Formato: `[P0|P1|P2] [ÁREA] tarea — criterio de aceptación`. Solo se marcan hechas con evidencia.

## P0 — Desbloquear la Fase 0/1

- [x] `[ENV]` Toolchain kernel: nightly fijado + `rust-src` + QEMU + OVMF instalados.
- [x] `[ENV]` Permisos `/dev/kvm` (grupo kvm) — verificado, QEMU arranca con `-enable-kvm`.
- [x] `[ARCH]` ADR-0001 escrito (estrategia D) — **pendiente de ratificación del usuario**.
- [ ] `[ARCH]` ADR-0002: licencia del proyecto y política de reutilización de código GPL.
- [x] `[ENV]` `Makefile` raíz con `setup/doctor/build/boot/lint` (audit/image/benchmark pendientes).
- [x] `[BOOT]` Primer arranque verificado en QEMU — 3/3 `make boot` PASS, evidencia en
      `tests/evidence/`.

## P1 — Base reproducible

- [ ] `[CI]` Pipeline: build + tests + arranque headless en cada push.
- [ ] `[TEST]` Test automático de arranque: falla si no aparece el marcador esperado en consola.
- [ ] `[DOC]` `COMPATIBILITY.md` con la primera matriz medida (syscalls soportadas).
- [ ] `[SEC]` `SECURITY.md`: threat model v0 y política de `unsafe`.
- [ ] `[TOOL]` Auditoría de `unsafe`: script que cuenta bloques y exige `// SAFETY:`.

## P2 — Siguientes

- [x] `[TEST]` Enlazado dinámico glibc validado (true, echo, dash, python3) — `scripts/dynlink.sh`.
- [x] [TEST] git --version en Rinux -> git 2.53.0, rc=0.
- [x] [NET] H-13: netlink RTM_NEWADDR responde (pid correcto + handler IPv4). Ver patches/0003.
- [ ] [NET] H-14: virtio-net legacy (I/O BAR is not supported).
- [x] [NET] Handshake TCP extremo a extremo: curl -> HTTP_BODY_OK (pcap completo, verificado).
- [x] [NET] H-15: bind a INADDR_ANY: lookup, matching de listener y listen de smoltcp corregidos (patches/0004). Pendiente: registrar en todas las interfaces (loopback incluido).
- [ ] [NET] http.server de CPython no llega a listen en Asterinas (se queda tras bind); diagnosticar getfqdn/DNS sin resolv.conf.
- [ ] `[TEST]` Ejecutar LTP (subconjunto) contra la base elegida y publicar tasa de éxito.
- [ ] `[BENCH]` Baseline de rendimiento vs Linux en QEMU (mismo hardware virtual).
- [ ] `[USERSPACE]` Init propio + utilidades base.

## P0 nuevos (descubiertos en el arranque)

- [ ] `[BOOT]` Diagnosticar el bucle de PID 1: el kernel respawnea init tras morir.
      Criterio: PID 1 vivo 60 s y shell utilizable.
- [x] `[BOOT]` Montajes `/proc`, `/sys`, `/dev` funcionando y validados (12/12 latidos).
- [ ] `[BASE]` Vendorizar Asterinas por commit en `kernel/base/` + `patches/0001-component-path.patch`.
- [ ] `[CI]` Script `scripts/ci.sh`: setup + build + boot, ejecutable en un comando.

## P0 de kernel (bloqueantes reales)

- [x] **H-08 / H-12**: `/proc/pid/exe` devolvía el script en vez del intérprete → bucle de init.
      Corregido en `patches/0002`, validado con `make repro-procfs` (PASS) y repro propio.
- [ ] **H-08 residual**: causa raíz de "procfs montado + proceso durmiendo → muere".
      Repro permanente: `make repro-procfs` (`tests/kernel/procfs-sleep/`).
      Siguiente paso: GDB con símbolos sobre el proceso que muere; breakpoints en el camino de
      expiración de `ManagedTimeout` y en la liberación de dentries de procfs por PID.
      Criterio de cierre: `make repro-procfs` imprime PASS.
- [x] `rseq` (334): decisión tomada — ENOSYS consciente (ver COMPATIBILITY.md); implementarlo requiere hooks de scheduler.
- [ ] Auditoría de syscalls con la lista Pareto de `research/linux-abi.md` (47 cubren programas reales).
