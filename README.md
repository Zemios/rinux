# Rinux

> Sistema operativo de nueva generación, compatible con el ecosistema Linux, escrito en Rust.

**Estado: Fase 0 — investigación y selección de base técnica.** Nada de lo que hay aquí está
validado todavía salvo lo que figure explícitamente como verificado en `PROJECT_STATE.md`.

## Qué es esto

Rinux no es un kernel de juguete ni una demo. El objetivo es construir un SO real —escritorio y
servidor— reutilizando lo que ya está resuelto en el ecosistema (drivers, ABI Linux, espacio de
usuario) e invirtiendo el esfuerzo en lo que aporta valor: seguridad de memoria, aislamiento de
componentes, observabilidad, actualizaciones atómicas y mantenibilidad a diez años.

## Documentos de referencia

| Documento | Contenido |
|---|---|
| `PROJECT_STATE.md` | Estado real, verificado, y siguiente objetivo. **Se lee primero.** |
| `ARCHITECTURE.md` | Arquitectura vigente |
| `ROADMAP.md` | Fases e hitos |
| `TASKS.md` | Backlog priorizado |
| `COMPATIBILITY.md` | Matriz de compatibilidad real |
| `MIGRATION.md` | Estrategia de migración C → Rust |
| `SECURITY.md` | Threat model e invariantes |
| `BENCHMARKS.md` | Metodología y resultados |
| `AGENTS.md` | Reglas permanentes para agentes |
| `documentation/adr/` | Decisiones arquitectónicas |
| `research/` | Investigación con fuentes |

## Entorno de desarrollo

Todo el desarrollo se hace **dentro de WSL2 Ubuntu** (sistema de ficheros ext4, no `/mnt/c`).
El repositorio vive en `/home/atton/rinux` y se accede desde Windows por
`\\wsl.localhost\Ubuntu\home\atton\rinux`.

```bash
make setup     # toolchain, dependencias, verificación del entorno
make build     # compila el kernel
make boot      # arranca en QEMU (headless, con salida por consola)
make test      # tests del proyecto
make lint      # fmt + clippy + auditoría de unsafe
```

## Nombre

"Rinux" es un nombre de trabajo. No implica afiliación con Linux Foundation, Linus Torvalds ni
ningún proyecto existente. Ver `documentation/adr/` y la sección de licencias en `AGENTS.md`.
