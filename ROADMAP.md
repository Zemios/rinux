# ROADMAP

Cada hito tiene un **criterio de aceptación verificable**. Un hito solo se marca [x] cuando existe
evidencia ejecutada en `PROJECT_STATE.md` o en `tests/artifacts/`.

## Fase 0 — Investigación y decisión (en curso)

- [x] Inspección del entorno real (hardware, toolchains, discos, virtualización).
- [x] Investigación de ecosistema (`research/`: Asterinas, landscape, ABI, skill migración).
- [x] ADR-0001: estrategia **D** (base Asterinas + capas propias).
- [ ] ADR-0002: licencia del proyecto y política de reutilización (MPL-2.0 vs GPL-2.0-only).
- [ ] ADR-0003: política de compatibilidad (qué garantizamos y qué no).
- [ ] Ratificación del usuario de ADR-0001.

**Criterio de salida:** los tres ADR aceptados y la base fijada por commit.

## Fase 1 — Base reproducible

- [x] Toolchain fijado y `make setup` idempotente.
- [x] Build del kernel (1 m 33 s en este equipo).
- [x] ISO propia con GRUB y consola serie.
- [ ] **Primer arranque verificado**: consola con `RINUX_BOOT_COMPLETE` y shell de initramfs.
      *(bloqueado por H-05 de `research/hallazgos-base-asterinas.md`; workaround en curso)*
- [ ] `make boot` verde en CI local (script, no manual).
- [ ] Baseline de arranque registrado (tiempo hasta marcador, RAM usada).

**Criterio de salida:** `make boot` imprime PASS de forma reproducible 3 veces seguidas.

## Fase 2 — Vendorización de la base

- [ ] Base fijada por commit bajo `kernel/base/` (`git subtree` o submódulo) con espejo local.
- [ ] `patches/` con los parches propios (empezando por el fix de H-05).
- [ ] Script `scripts/sync-base.sh` que actualiza la base y reaplica parches.
- [ ] `make lint` y `make test` sobre la base vendorizada.

**Criterio de salida:** build reproducible desde un clon limpio sin pasos manuales.

## Fase 3 — Conformidad Linux medida

- [ ] LTP (subconjunto) ejecutado; tasa de éxito publicada en `COMPATIBILITY.md`.
- [ ] gVisor syscall tests ejecutados.
- [ ] Lista de syscalls implementadas vs. fallidas (no "soportadas" sin test).
- [ ] Test diferencial contra Linux para 20 llamadas clave.

**Criterio de salida:** número real de syscalls validadas y regresiones detectadas.

## Fase 4 — Sistema mínimo propio

- [ ] Init propio en Rust (no systemd) con supervisión y reinicio de servicios.
- [ ] Utilidades base (coreutils-rs o propias) en la imagen.
- [ ] FS persistente + shell + red.
- [ ] Actualización atómica A/B con rollback probado.

**Criterio de salida:** arrancar, ejecutar un servicio, actualizar, hacer rollback y volver a
arrancar, todo automático.

## Fase 5 — Escritorio y hardware

- [ ] Framebuffer + input + DRM/KMS.
- [ ] Compositor Wayland.
- [ ] NVMe/USB/Ethernet en hardware físico seleccionado.
- [ ] Documento de hardware soportado (lista corta y honesta).

## Riesgos abiertos

| ID | Riesgo | Mitigación |
|---|---|---|
| R-01 | Dependencia de Asterinas | pin por commit + espejo + capacidad de fork |
| R-02 | Hardware físico limitado | empezar por virtual y especificaciones públicas |
| R-03 | ABI incompleta | medir con LTP/gVisor, publicar tasa real |
| R-04 | Entorno de desarrollo (C: casi lleno, incidente 0001) | distro en D:, backups por ciclo |
