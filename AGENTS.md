# AGENTS.md — Reglas permanentes del proyecto Rinux

> Este fichero se carga en cada sesión. Si contradice a un documento de `documentation/adr/`,
> gana el ADR (son decisiones fechadas y justificadas). Si contradice a `PROJECT_STATE.md`
> sobre el estado real, gana `PROJECT_STATE.md`.

## 1. Misión

Construir un sistema operativo real, utilizable en escritorio y servidor, compatible con el
ecosistema Linux, con Rust como lenguaje principal. Prioridad: base técnicamente sólida y
verificable sobre la que iterar años, no una demo.

## 2. Reglas duras (no negociables)

1. **Nada se marca como hecho sin evidencia ejecutada.** Compilar no es funcionar. Un test que
   pasa es evidencia; un README no lo es. Clasificación obligatoria: `no iniciado / investigado /
   diseñado / implementado / compilado / probado / validado / estable / bloqueado`.
2. **Prohibido simular avances.** Sin benchmarks inventados, sin mocks presentados como
   funcionalidad, sin "debería funcionar".
3. **`unsafe` justificado.** Todo bloque `unsafe` lleva un comentario `// SAFETY:` que enumera
   las invariantes que el llamante debe garantizar. El ámbito debe ser mínimo. Prohibido agrupar
   bloques para maquillar métricas.
4. **Rust seguro por defecto.** C, C++ y ensamblador solo donde sean técnicamente necesarios, y
   encapsulados tras una interfaz segura.
5. **Rendimiento medido, no supuesto.** Rust no es automáticamente más rápido que C. Cualquier
   afirmación de rendimiento requiere benchmark reproducible con metodología en `BENCHMARKS.md`.
6. **Todo cambio de arquitectura se registra en un ADR** antes de implementarlo, no después.
7. **No destructivo.** Prohibido tocar discos físicos, bootloader del anfitrión, particiones o
   configuración sensible de Windows sin autorización explícita del usuario. Todo arranque de
   pruebas ocurre en QEMU con imágenes en el repo o en `/var/tmp/rinux`.
8. **Licencias primero.** Antes de copiar código de terceros: identificar licencia, conservar
   avisos, y registrar la decisión en `documentation/adr/`. Traducir C a Rust **no** elimina las
   obligaciones de la GPL.
9. **Espacio en disco.** `C:` tiene ~5 GB libres: prohibido escribir artefactos grandes ahí.
   Builds, imágenes y clones van a `/home/atton/...` (ext4 WSL) o `D:`.
10. **Idioma**: documentación y commits en español; código, identificadores y mensajes de error en
    inglés.

## 3. Entorno de trabajo (verificado 2026-11-30)

| Elemento | Valor |
|---|---|
| Host | Windows 11, AMD Ryzen 5 7600X (6C/12T), 31.2 GB RAM |
| Entorno de build | WSL2 Ubuntu, kernel 6.6.87.2, 12 vCPU, 15 GB RAM |
| Repo | `/home/atton/rinux` (ext4) ↔ `\\wsl.localhost\Ubuntu\home\atton\rinux` |
| Toolchain host | rustc 1.100.0 (Windows MSVC) — **no se usa para el kernel** |
| Toolchain WSL | nightly + `rust-src` (fijado en `rust-toolchain.toml`) |
| Emulación | QEMU (ver `make setup`) |
| Discos | `C:` ~5 GB libres (crítico), `D:` ~620 GB libres |

Ejecutar comandos Linux siempre con: `wsl -d Ubuntu -- bash -lc "..."` desde PowerShell.

## 4. Delegación a subagentes

- Modelos económicos por defecto: `opencode-go/beam-free`, `opencode-go/iceman-contributor-free`,
  `opencode-go/claude-haiku-5.5`, `opencode-go/gpt-6-luna`.
- El agente principal **no delega**: decisiones de arquitectura, seguridad de memoria,
  concurrencia, ABI, revisión de código crítico, integración de subsistemas, priorización.
- Cada subagente recibe: objetivo, contexto acotado, ficheros, restricciones, criterios de
  aceptación, formato de salida y ámbito de escritura **exclusivo** (una ruta por agente).
- Los subagentes escriben en `research/` o en su módulo asignado; nunca en documentos raíz ni
  en el mismo fichero que otro agente.
- Todo resultado de subagente se revisa: si una afirmación no tiene fuente o evidencia ejecutada,
  se degrada a `UNVERIFIED` en el documento consolidado.

## 5. Git

- `main`: siempre compila y arranca. Nada roto.
- Ramas: `research/<tema>`, `feat/<modulo>`, `fix/<bug>`, `docs/<tema>`.
- Commits pequeños y frecuentes, en imperativo, con prefijo: `feat:`, `fix:`, `docs:`,
  `research:`, `test:`, `build:`, `chore:`. Cuerpo del commit explicando **qué se verificó**.
- Prohibido `git push --force` sobre `main`; prohibido publicar el repo sin autorización.

## 6. Documentos y fuente de verdad

| Documento | Dueño | Regla |
|---|---|---|
| `PROJECT_STATE.md` | agente principal | se actualiza al final de cada ciclo, con evidencia |
| `ARCHITECTURE.md` | agente principal | solo cambia con ADR aprobado |
| `ROADMAP.md` / `TASKS.md` | agente principal | hitos con criterio de aceptación verificable |
| `research/*.md` | subagentes | datos + fuentes; conclusiones marcadas como tales |
| `documentation/adr/NNNN-*.md` | agente principal | inmutable una vez aceptado (se supera con otro ADR) |

No se duplica información entre documentos: se enlaza.

## 7. Criterios de calidad (definición de "hecho")

Compila sin warnings nuevos · tests pasan · `cargo fmt` y `clippy` limpios en el diff ·
sin `unsafe` sin `// SAFETY:` · documentación actualizada · sin TODOs que impidan funcionar ·
reproducible desde `make setup` en máquina limpia · commit con evidencia.
