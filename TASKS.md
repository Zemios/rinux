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

- [ ] `[TEST]` Ejecutar LTP (subconjunto) contra la base elegida y publicar tasa de éxito.
- [ ] `[BENCH]` Baseline de rendimiento vs Linux en QEMU (mismo hardware virtual).
- [ ] `[USERSPACE]` Init propio + utilidades base.

## P0 nuevos (descubiertos en el arranque)

- [ ] `[BOOT]` Diagnosticar el bucle de PID 1: el kernel respawnea init tras morir.
      Criterio: PID 1 vivo 60 s y shell utilizable.
- [ ] `[BOOT]` Montajes `/proc`, `/sys`, `/dev` funcionando (hoy no se validan).
- [ ] `[BASE]` Vendorizar Asterinas por commit en `kernel/base/` + `patches/0001-component-path.patch`.
- [ ] `[CI]` Script `scripts/ci.sh`: setup + build + boot, ejecutable en un comando.
