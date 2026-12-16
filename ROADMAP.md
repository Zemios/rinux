# ROADMAP

Cada hito tiene un **criterio de aceptación verificable**. Un hito solo se marca [x] cuando existe
evidencia ejecutada en [PROJECT_STATE](PROJECT_STATE.md) o en [tests/evidence](tests/evidence/README.md).

## Fase 0 — Investigación y decisión (en curso)

- [x] Inspección del entorno real (hardware, toolchains, discos, virtualización).
- [x] Investigación de ecosistema (`research/`: Asterinas, landscape, ABI, skill migración).
- [x] ADR-0001: estrategia **D** (base Asterinas + capas propias).
- [ ] Ratificación de [ADR-0002](documentation/adr/0002-licencia.md), propuesta ya escrita.
- [ ] ADR-0003: política de compatibilidad (qué garantizamos y qué no).
- [ ] Ratificación del usuario de ADR-0001.

**Criterio de salida:** los tres ADR aceptados y la base fijada por commit.

## Fase 1 — Base reproducible

- [x] Toolchain fijado por la base y comprobado por el preflight.
- [ ] Revalidar `make setup` dos veces en un host vacío.
- [x] Compilación del kernel en la base fijada. El tiempo con caché no sirve de referencia de rendimiento.
- [x] ISO propia con GRUB y consola serie.
- [x] Primer arranque verificado con consola serie y shell de initramfs en KVM.
- [x] `make boot` y `make stability` verdes en CI local TCG.
- [ ] Baseline de arranque registrado (tiempo hasta marcador, RAM usada).

**Criterio de salida:** `make boot` imprime PASS de forma reproducible 3 veces seguidas.

## Fase 2 — Vendorización de la base

- [x] Base y vDSO fijados en `kernel/base.lock`, checkouts externos verificados antes del build.
- [ ] Evaluar el espejo local sin convertir la base en una copia dentro del repo.
- [x] Ocho parches de Rinux comprobados por `make verify-base`.
- [ ] Script `scripts/sync-base.sh` que actualiza la base y reaplica parches.
- [ ] `make lint` y `make test` sobre la base vendorizada.

**Criterio de salida:** build reproducible desde un clon limpio sin pasos manuales.

## Fase 3 — Conformidad Linux medida

- [ ] LTP (subconjunto) ejecutado; tasa de éxito publicada en `COMPATIBILITY.md`.
- [ ] gVisor syscall tests ejecutados.
- [x] [Sonda diferencial](tests/evidence/threads-2026-12-16.txt) de mutex, condición y timeout.
- [x] Inventario de la sonda con números directos, otras llamadas observadas y avisos sin implementar.
- [ ] Extender el inventario a los demás programas sin confundir despacho con conformidad.
- [x] Test diferencial contra Linux para 20 llamadas clave, más 22 escenarios de comportamiento.

**Criterio de salida:** número real de syscalls validadas y regresiones detectadas.

## Fase 4 — Sistema mínimo propio

- [ ] Init propio en Rust (no systemd) con supervisión y reinicio de servicios.
- [ ] Utilidades base (coreutils-rs o propias) en la imagen.
- [x] [Persistencia ext2](tests/evidence/storage-2026-12-16.txt) en dos arranques con disco virtual efímero.
- [ ] Sistema integrado con FS persistente, servicios propios, shell y red.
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
