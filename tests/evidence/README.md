# Evidencia de pruebas

Los logs completos de QEMU viven en `tests/artifacts/` (ignorados por git por tamaño y ruido ANSI).
Aquí se guarda el **extracto** que justifica cada afirmación de `PROJECT_STATE.md`.

| Fecha | Prueba | Resultado | Fichero |
|---|---|---|---|
| 2026-11-30 20:05 | Arranque de `build/rinux.iso` en QEMU (KVM, OVMF, 2 vCPU) | PASS (`RINUX_BOOT_COMPLETE`) | `boot-2026-11-30.txt` |
