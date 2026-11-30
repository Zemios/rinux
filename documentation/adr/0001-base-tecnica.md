# ADR-0001 — Elección de la base técnica de Rinux

- **Estado:** aceptado (provisional, revisable con evidencia nueva)
- **Fecha:** 2026-11-30
- **Decisores:** agente principal (arquitecto), pendiente de validación del usuario
- **Supera a:** —
- **Relacionado:** ADR-0002 (licencias), ADR-0003 (compatibilidad Linux)

## Contexto

Rinux debe ser un SO real (escritorio y servidor), compatible con el ecosistema Linux y con Rust
como lenguaje principal. Hay cuatro estrategias posibles (A: migrar Linux incrementalmente,
B: reimplementar Linux desde cero, C: partir de un kernel existente en Rust, D: híbrida).

La restricción dominante **no es el lenguaje, son los controladores**. Un kernel nuevo sin drivers
no arranca en hardware real. Linux tiene ~30 M de líneas y décadas de soporte de hardware; ninguna
reimplementación desde cero es viable a corto plazo, ni con IA.

## Evidencia recogida (verificada en este host)

| Hecho | Evidencia |
|---|---|
| Asterinas compila en **1 m 33 s** desde cero en este equipo | `cargo osdk build` (log en `PROJECT_STATE.md`) |
| Genera ELF multiboot2 + ISO híbrida (165–172 MB) | `target/osdk/asterinas-osdk-bin.iso` |
| Licencia **MPL-2.0** (copyleft por fichero, permite ficheros propietarios) | `LICENSE-MPL` |
| Actividad: último commit **2026-11-26** | `git log -1` |
| Toolchain fijado y reproducible (`nightly-2026-11-16` + 4 targets) | `rust-toolchain.toml` |
| Soporte declarado: x86-64 **Tier 1**, ARM/RISC-V Tier 2, LoongArch Tier 3 | `README.md` |
| Suites de conformidad integradas: **LTP, gVisor, pjdfstest, xfstests**, kselftest | `Makefile` (variables `CONFORMANCE_TEST_SUITE`) |
| Distribución propia ya existente: **Asterinas NixOS** con systemd | `Makefile` targets `nixos`/`run_nixos` |
| Arquitectura *framekernel*: kernel mínimo + OSTD como única capa `unsafe` | `ostd/`, `kernel/core` |
| Requiere vDSO de Linux (`linux_vdso`) → uso deliberado de binarios del ecosistema | `check_vdso` en `Makefile` |

## Opciones evaluadas

### A — Migración incremental de Linux (Rust for Linux)
- **A favor:** compatibilidad y drivers totales desde el día 1; comunidad enorme.
- **En contra:** el ritmo lo marcan los maintainers de Linux; la mayoría del código seguirá siendo
  C durante décadas; las decisiones históricas (monolítico, `unsafe` por diseño, ABI interna
  inestable) condicionan todo; no permite las innovaciones de Rinux (aislamiento, reinicio de
  drivers, observabilidad) sin un fork que pierde el upstream.
- **Veredicto:** no sirve como base de Rinux, sí como **fuente de referencia y de UAPI**.

### B — Reimplementación limpia compatible con Linux
- **A favor:** libertad total de diseño; sin deuda histórica.
- **En contra:** coste de drivers y de ABI inasumible; años hasta el primer escritorio útil.
- **Veredicto:** inviable como punto de partida. Se puede adoptar como principio en módulos nuevos.

### C — Partir de un kernel existente en Rust (Asterinas)
- **A favor:** ya implementa ABI Linux, SMP, drivers virtio/NVMe, red, FS, y tiene arnés de
  conformidad (LTP/gVisor) y una distribución con systemd. Compila y arranca en este equipo.
  MPL-2.0 permite construir producto encima.
- **En contra:** dependencia de un proyecto de terceros (bus factor, gobernanza), madurez aún
  inferior a Linux, cobertura de hardware físico limitada, y riesgo de que sus decisiones no
  coincidan con la visión de Rinux.
- **Veredicto:** **mejor base disponible**, con mitigaciones.

### D — Híbrida
- Tomar C como base + reutilizar UAPI/headers de Linux, herramientas GNU en espacio de usuario,
  systemd vía NixOS, y desarrollar en Rust los subsistemas diferenciales de Rinux.
- Es C con una política explícita de reutilización y de propiedad de cada capa.

## Matriz de decisión (pesos 1–5, puntuación 0–5)

| Criterio | Peso | A | B | C | D |
|---|---|---|---|---|---|
| Viabilidad a 12 meses | 5 | 5 | 0 | 5 | **5** |
| Compatibilidad binaria Linux | 5 | 5 | 1 | 4 | **4** |
| Compatibilidad de drivers | 5 | 5 | 0 | 3 | **3** |
| Seguridad (aislamiento, unsafe acotado) | 4 | 1 | 5 | 4 | **4** |
| Rendimiento (potencial y medible) | 3 | 3 | 4 | 3 | **3** |
| Mantenibilidad | 4 | 2 | 3 | 4 | **4** |
| Madurez del código | 4 | 5 | 0 | 3 | **3** |
| Licencia (permite producto y comunidad) | 3 | 1 | 5 | 5 | **5** |
| Coste inicial | 3 | 2 | 0 | 5 | **4** |
| Coste de mantenimiento | 3 | 2 | 1 | 4 | **4** |
| Paralelización del trabajo (IA/agentes) | 4 | 2 | 1 | 5 | **5** |
| Dependencia de terceros (menos es mejor) | 3 | 2 | 5 | 2 | **3** |
| Evolución a 10 años | 5 | 2 | 4 | 4 | **4** |

**Puntuación ponderada:** A = 129 · B = 104 · C = 171 · **D = 177** (sobre 245).

La diferencia entre C y D es pequeña y deliberada: **D es C con reglas explícitas** sobre qué se
hereda, qué se reescribe y qué se aporta.

## Decisión

**Se adopta la Estrategia D**, materializada como:

1. **Base de kernel:** Asterinas, fijada por commit y consumida como *vendor* controlado
   (`kernel/base/`), con nuestros cambios en `patches/`. Nunca se sigue su `main` a ciegas.
2. **Propiedad de Rinux:** todo lo que diferencia al producto vive en crates propios:
   init/servicios, distribución, actualizaciones atómicas, observabilidad, políticas de seguridad,
   herramientas. No se toca el kernel salvo necesidad demostrada.
3. **Compatibilidad:** se hereda la ABI Linux de Asterinas y se mide con LTP/gVisor; las
   divergencias se documentan en `COMPATIBILITY.md`.
4. **Reutilización de Linux:** solo **UAPI** (números de syscall, structs, constantes) y
   herramientas de espacio de usuario. **Prohibido** enlazar código GPL-2.0-only del kernel en
   nuestro binario (ver ADR-0002).
5. **Rust first:** todo código nuevo en Rust; C/asm solo encapsulado y justificado.

## Consecuencias

**Positivas:** primer arranque verificable en días, no años; heredamos arnés de conformidad;
podemos centrar el esfuerzo en lo diferencial; base de código Rust auditable.

**Negativas / riesgos asumidos:**
- **R-01 Dependencia de Asterinas.** Mitigación: pin por commit, espejo local, y capacidad de
  mantener un fork (su licencia lo permite).
- **R-02 Cobertura de hardware físico.** Mitigación: fase de hardware empieza con virtualización y
  dispositivos con especificación pública; no prometemos escritorio en hardware arbitrario.
- **R-03 Madurez de la ABI.** Mitigación: suite de conformidad como puerta de calidad.
- **R-04 Divergencia de visión.** Mitigación: nuestro código fuera del kernel; parches mínimos.

## Criterios de revisión

Este ADR se revisa si: (a) Asterinas deja de tener actividad > 6 meses; (b) su tasa de LTP cae o
no progresa; (c) necesitamos un cambio de arquitectura que su diseño impida; (d) aparece una base
en Rust objetivamente superior.

## Pendiente

- Ratificación por el usuario.
- Contrastar con los informes de `research/` cuando estén consolidados (asterinas, landscape, abi).
