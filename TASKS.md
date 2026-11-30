# TASKS — backlog priorizado

Formato: `[P0|P1|P2] [ÁREA] tarea — criterio de aceptación`. Solo se marcan hechas con evidencia.

## P0 — Desbloquear la Fase 0/1

- [ ] `[ENV]` Toolchain kernel: nightly fijado + `rust-src` + QEMU + OVMF instalados —
      `make setup` termina en verde y `cargo +nightly --version` funciona.
- [ ] `[ENV]` Permisos `/dev/kvm` para el usuario — `test -r /dev/kvm` OK y QEMU arranca con
      `-enable-kvm`.
- [ ] `[ARCH]` ADR-0001: elección de base técnica (A/B/C/D) con matriz de decisión y evidencia.
- [ ] `[ARCH]` ADR-0002: licencia del proyecto y política de reutilización de código GPL.
- [ ] `[ENV]` `Makefile` raíz con `setup/build/boot/test/lint/audit/image/benchmark`.
- [ ] `[BOOT]` Primer arranque verificable en QEMU con log guardado en `tests/artifacts/`.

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
