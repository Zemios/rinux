# PROJECT_STATE

> Fuente de verdad del estado real. **Se lee antes de trabajar.** Cada línea marcada como
> verificada tiene un comando o log que la respalda. Última actualización: 2026-11-30.

## Resumen

| Campo | Valor |
|---|---|
| Fase | 0 — investigación y selección de base técnica |
| Base técnica | **Pendiente de ADR-0001** (no se escribe kernel propio hasta decidir) |
| Último commit validado | `` (ver `git log`) |
| Kernel que arranca | **ninguno todavía** — objetivo inmediato |
| Tests ejecutados | preflight de entorno únicamente |
| Bloqueos | ninguno activo |

## Entorno verificado (2026-11-30)

| Hecho | Evidencia |
|---|---|
| Host Windows 11, Ryzen 5 7600X 6C/12T, 31.2 GB RAM | `Get-CimInstance Win32_Processor` |
| WSL2 Ubuntu, kernel 6.6.87.2, 12 vCPU, 15 GB RAM | `uname -a`, `nproc`, `free -g` |
| Ext4 WSL: 929 GB libres; `C:` 5.5 GB libres | `df -h` |
| Docker 28.4.0 disponible | `docker version` |
| Rust host 1.100.0 MSVC; WSL rustup con stable linux | `rustc --version`, `rustup show` |
| `/dev/kvm` existe pero el usuario no está en el grupo `kvm` | `ls -l /dev/kvm` + test de lectura |
| Red hacia GitHub y crates.io funciona desde WSL | `git ls-remote` |

## Componentes

| Componente | Estado | Evidencia |
|---|---|---|
| Repositorio y convenciones | implementado | este commit |
| Documentación base | implementado (parcial) | README, AGENTS, este fichero |
| Investigación de ecosistema | en curso (subagentes) | `research/` |
| Toolchain kernel en WSL | en curso | `make setup` |
| Arranque verificable en QEMU | **no iniciado** | — |

## Errores conocidos

1. `/dev/kvm` sin permisos para el usuario → QEMU iría por TCG (10-50x más lento). Pendiente:
   `sudo usermod -aG kvm $USER` + reinicio de sesión WSL.
2. `cargo`/`rustup` no están en `PATH` de shells no interactivos → todos los scripts deben
   hacer `export PATH="$HOME/.cargo/bin:$PATH"`.

## Siguiente objetivo

Arrancar una imagen real en QEMU dentro de WSL y capturar el log de arranque como evidencia
(criterio: consola de serie con banner del kernel + prompt de usuario o test de LTP mínimo).
Precedido obligatoriamente por ADR-0001 (elección de base).

## Pruebas ejecutadas

| Fecha | Prueba | Resultado |
|---|---|---|
| 2026-11-30 | preflight de entorno | OK (salvo kvm y PATH, documentados) |
