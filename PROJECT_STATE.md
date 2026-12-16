# PROJECT_STATE

**Estado comprobado el 16 de diciembre de 2026.** La [matriz](COMPATIBILITY.md)
indica qué se midió; las [evidencias](tests/evidence/README.md) enlazan las
salidas, huellas y comandos. Los apuntes de noviembre y principios de diciembre
se conservan como bitácora, no como una descripción del estado actual.

## Resumen

| Área | Resultado |
|---|---|
| Base | Asterinas `8c3943b`, vDSO `8af5717`, ocho parches y nightly del 16 de noviembre. Checkouts externos, no un submódulo |
| Validación integrada | Clon limpio de [56d0fba](https://github.com/Zemios/rinux/commit/56d0fbabc05f126b730941484f38371d6c150b66) con dependencias ya provisionadas y caché de Cargo. `make verify` en TCG sin KVM |
| Arranque | GRUB y OVMF, cuatro montajes correctos, un único inicio y 12 latidos de PID 1 en 60 segundos del invitado |
| Fase 3 | Misma sonda estática en Linux y Rinux. 42/42 en cada lado, 0 fallos y 0 omisiones. Los 20 casos ABI directos son parte de los 42 |
| Aplicaciones | `true`, `echo`, `dash`, Git 2.47.3 y Python 3.13.5 con glibc. [Objeto local Git/Python](tests/evidence/git-python-2026-12-16.txt) con la misma identidad y contenido que en Linux |
| Red | Netlink, TCP local y dos HTTP 200 desde el host a una VM aislada. El listener comodín usa la interfaz elegida |
| Servidor estándar | [`make net-http-stdlib`](tests/evidence/http-stdlib-2026-12-16.txt) aparte de `make verify`. Dos GET correctos en `python3 -m http.server`, atendidos por dos hilos del mismo proceso con resolución local |
| Configuración IPv4 | `make repro-ifconfig` cambia y lee IPv4 y máscara. [El TCP a la dirección propia](tests/evidence/local-ipv4-2026-12-16.txt) funciona después del cambio. El volcado de rutas no está disponible y los cambios de flags quedan fuera |
| Última verificación | [`make verify-full`](tests/evidence/verify-resize-full-2026-12-16.txt) pasó en el árbol de `4b8d1de`. Catorce arranques TCG, 25 tests del runner y ocho parches comprobados |
| Persistencia en VM | [Ext2 de 4 KiB](tests/evidence/storage-resize-2026-12-16.txt). Seis tamaños, sobrescritura, permisos y truncado más ampliación. [Renombrado entre directorios](tests/evidence/storage-move-2026-12-16.txt) y [reemplazo de destino](tests/evidence/storage-replace-2026-12-16.txt) con lecturas distintas por descriptor anterior y nombre. La imagen no cambia al leer |
| Consola y herramientas | [Sesión interactiva](tests/evidence/shell-2026-12-16.txt) y [empaquetado determinista del initramfs](tests/evidence/initramfs-2026-12-16.txt) |
| Concurrencia POSIX | [Tres casos adicionales](tests/evidence/threads-2026-12-16.txt) en Linux y Rinux: mutex, condición y timeout |
| Aún sin verificar | Instalación automática desde un host vacío, LTP, gVisor, recuperación tras corte, hardware físico y paridad completa |

El [parche 0005](patches/0005-tsc-coeff-window.patch) acota el producto de
la frecuencia TSC por los segundos de ventana. Se observaron dos pánicos
antes de llegar a PID 1. Los cinco tests de host incluyen la aserción
original, las tasas observadas, los límites inválidos y la conversión normal.
El nuevo kernel arrancó en TCG. Esto no demuestra precisión del reloj.
El [estado de upstream](documentation/upstream/README.md) se revisó sin
cambiar las propuestas existentes.

## Próximo hito

La [línea de evolución completa](documentation/goals/evolucion-rinux.md)
conserva los frentes activos y las pruebas. Lo inmediato es verificar más
operaciones de aplicaciones reales, sincronizar rutas tras reconfigurar
una interfaz y medir una carga de E/S más allá de un único registro.

## Bitácora histórica

El arranque interactivo y las tres ejecuciones antiguas se anotaron en KVM.
La repetición de diciembre usó TCG. En particular, el extracto de noviembre
solo conserva el marcador, no los 12 latidos. La hipótesis inicial de H-08
sobre el temporizador quedó descartada al encontrar H-12. El registro del
4 de diciembre de Git 2.53.0 no aparece en su extracto dinámico; la nueva
medición de Git usa el ejecutable Debian de la tabla anterior.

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

## Componentes (registro histórico)

| Componente | Estado | Evidencia |
|---|---|---|
| Repositorio y convenciones | implementado | este commit |
| Documentación base | implementado (parcial) | README, AGENTS, este fichero |
| Investigación de ecosistema | en curso (subagentes) | `research/` |
| Toolchain kernel en WSL | en curso | `make setup` |
| Arranque verificable en QEMU | **validado** (3/3 `make boot` PASS) |
| PID 1 | Marcador de arranque y shell. La prueba de 60 s se registra aparte | `tests/evidence/boot-2026-11-30.txt` |


## Incidente 0001 (2026-11-30)

Pérdida del vhdx de WSL por `wsl --unregister` sobre una distro importada in-place. Detalle y
medidas correctivas en `documentation/incidents/0001-wsl-vhdx-loss.md`. El repo se recuperó del
bundle de `D:\WSL-backup`.

## Entorno reconstruido (verificado 2026-11-30, tras incidente)

| Hecho | Evidencia |
|---|---|
| Distro Ubuntu nueva en `D:\WSL\Ubuntu` (no en C:) | `wsl --install --location` |
| QEMU 10.2.1, gcc, make, busybox, xorriso, OVMF | `qemu-system-x86_64 --version` |
| `atton` con sudo NOPASSWD y grupo `kvm` | `id -nG`, `sudo -n true` |
| KVM accesible (RW) | `ls -l /dev/kvm` |
| Rust + nightly-2026-11-16 (pin de Asterinas) + nightly | `rustup toolchain list` |
| Repo restaurado desde bundle | `git log` |

## Errores conocidos en noviembre

1. `/dev/kvm` sin permisos para el usuario → QEMU iría por TCG (10-50x más lento). Pendiente:
   `sudo usermod -aG kvm $USER` + reinicio de sesión WSL.
2. `cargo`/`rustup` no están en `PATH` de shells no interactivos → todos los scripts deben
   hacer `export PATH="$HOME/.cargo/bin:$PATH"`.


## Arranque: bitácora de intentos (2026-11-30)

Objetivo: consola serie con marcador `RINUX_BOOT_COMPLETE`. **Estado: NO verificado todavía.**

| # | Método | Resultado | Causa raíz observada |
|---|---|---|---|
| 1 | `-kernel` ELF (multiboot2) | FAIL | QEMU solo implementa Multiboot v1: "Cannot load x86-64 image, give a 32bit one" |
| 2 | ISO OSDK + BIOS (SeaBIOS) | FAIL | se queda en "Booting from DVD/CD..." (GRUB sin salida serie) |
| 3 | ISO OSDK + OVMF | FAIL | la ISO no era híbrida (faltaba `grub-efi-amd64-bin`) |
| 4 | ISO OSDK híbrida + OVMF | FAIL | GRUB: "no suitable video mode found" |
| 5 | ISO propia, GRUB serie, mb2 | FAIL | mismo error de vídeo (GRUB intenta modo gráfico) |
| 6 | ISO propia + `insmod all_video` + `gfxpayload=keep` | PARCIAL | desaparece el error de vídeo; aparece "WARNING: no console will be available to OS" y no continúa |
| 7 | `linux-efi-handover64` con `linuxefi` | FAIL | `linuxefi` no existe en GRUB 2.14 |
| 8 | idem con `linux` | FAIL | "invalid magic number": el artefacto no es bzImage (el protocolo GRUB no cambia el binario) |
| 9 | PVH (`--features pvh_boot`) + `-kernel` | PARCIAL | QEMU acepta y arranca ("Booting from ROM.."), nota `.note.Xen` presente, pero **sin salida** por serie ni por `hvc0` |
| 10 | ISO + `--strip-elf` | en curso | hipótesis: carga lenta de un ELF de 159 MB por CD emulado |

Lecciones:
- El protocolo de arranque **se elige al compilar** (features), no solo en la config de GRUB.
- La ruta soportada por Asterinas es GRUB + OVMF con `-display vnc`; reproduciendo su
  `tools/qemu_args.sh` (chardev mux + `isa-debug-exit`) es la referencia a batir.
- Falta un paso de diagnóstico decisivo: ver por qué el kernel no emite tras el salto (GDB en
  `-s -S` o `-d int`), que es la siguiente acción si el intento 10 falla.


## Arranque verificado (2026-11-30 20:05)

**Evidencia:** `tests/evidence/boot-2026-11-30.txt` · log completo en
`tests/artifacts/rinux-v3-20261130-200519.log` (no versionado).

Cadena completa observada en consola serie: GRUB (multiboot2) → OSTD (allocator de frames, page
tables, x2APIC, IOAPIC, TSC 4,69 GHz, ACPI, detección de QEMU) → componentes (Bootstrap/Kthread/
Process) → PID 1 ejecuta `/init` del initramfs → `RINUX_BOOT_COMPLETE` → busybox ash interactivo.

Lo que **no** está validado todavía:
- El init se **reinicia en bucle** (PID 1 muere tras el montaje); hay que diagnosticarlo.
- Solo 2 vCPU, sin red, sin FS persistente, sin LTP.
- No hay test automático de no-regresión en cada commit (`make boot` existe, pero no CI aún).

## Reproducibilidad (criterio de Fase 1)

`make boot` ejecutado **3 veces consecutivas: PASS 3/3** (2026-11-30 20:12). Cada ejecución
reconstruye initramfs + ISO y arranca en QEMU hasta el marcador.

## Reproducción original en WSL (noviembre)

```bash
wsl -d Ubuntu -- bash -lc 'cd ~/rinux && make setup && make build && make boot'
```

## Vendorización y licencia (2026-12-01)

- `kernel/base.lock` fija URL + commit + vDSO + lista de parches. `scripts/base.sh` hace
  fetch/apply/revert/status; `make setup` lo ejecuta y `make base` muestra el estado real.
- **`patches/0001-component-path.patch` validado A/B** (ver H-10): arregla el parser de componentes
  cuando la ruta contiene `src/`. Con el parche, la ruta del checkout deja de importar.
- **ADR-0002** propone **MPL-2.0** para el código propio (coherente con la base, copyleft por
  fichero, permite producto) y fija la política: de Linux solo UAPI, nunca implementación.
  `LICENSE` añadido. **Pendiente de ratificación del propietario.**

## Verificación en un comando (2026-12-03)

`make ci` ejecuta doctor → build → boot (marcador) → estabilidad 60 s y falla si cualquier paso
falla. `make repro-procfs` reproduce H-08 de forma determinista y hoy **falla a propósito**: es el
bug documentado, no una regresión nuestra.

## Causa raíz de H-08 encontrada (2026-12-03)

**H-12: `/proc/pid/exe` devuelve la ruta del script, no la del intérprete.** Consecuencia: busybox
despacha sus applets con `execve("/proc/self/exe")`, que re-ejecuta `/init` → bucle de
generaciones → el "init que se reinicia" y el "sleep que mata al proceso" eran el mismo síntoma.

Evidencia: traza instrumentada (`execve path=/proc/self/exe` por generación) y
`readlink /proc/self/exe` → `/init` en lugar de `/bin/sh`. Repro propio:
`tests/kernel/proc-self-exe/`.

Arreglo localizado, **no aplicado aún**: usar `ProgramToLoad::elf_path()` en `process/execve.rs`
y fijar la ruta del `ProcessVm` del init tras resolver el shebang (ver H-12).

## H-08 cerrado (2026-12-03)

Causa raíz H-12 (`/proc/pid/exe` devolvía el script) **corregida** en
`patches/0002-proc-exe-interpreter.patch` y validada:

| Comprobación | Antes | Después |
|---|---|---|
| `readlink /proc/self/exe` | `/init` | `/bin/busybox` |
| `tests/kernel/proc-self-exe` | EXE_BUG_PRESENTE | **EXE_OK** |
| `tests/kernel/procfs-sleep` | 142 reinicios | **PASS**, 1 init |
| `make ci` | — | **PASS** (doctor, build, boot, stability 12/12) |

## Cierre de la lista de trabajo (2026-12-03)

| Tarea | Estado | Evidencia |
|---|---|---|
| Init monta /proc, /sys y /dev | **hecho** | `test/artifacts/mounts.log`: 3 montajes OK, /proc/version legible, 12/12 latidos |
| rseq (334) | **decisión documentada**: ENOSYS consciente | COMPATIBILITY.md (implementarlo a medias sería inseguro) |
| Conformidad medida | **hecho**: 15/15, 0 divergencias | `tests/evidence/conformance-20261203-1816.txt`, `make conformance` |
| Propuesta upstream | **enviada** | [PR #4364](https://github.com/asterinas/asterinas/pull/4364) y [PR #4365](https://github.com/asterinas/asterinas/pull/4365), ambos OPEN y MERGEABLE |

## Hito: enlazado dinámico glibc validado (2026-12-04)

Binarios reales de Ubuntu ejecutándose sobre Rinux: `/bin/true`, `/bin/echo` (coreutils),
`/bin/dash` (shell POSIX dinámica) y `python3` con stdlib (`print(1)` → `1`, rc=0).
Método y límites en research/glibc-dynamic.md; evidencia en tests/evidence/dynlink-2026-12-04.txt.
El único hueco observado es `rseq` (334), que glibc tolera.

## Aplicaciones reales sobre Rinux (2026-12-04)

| Aplicación | Resultado |
|---|---|
| /bin/true, /bin/echo (coreutils) | rc=0 |
| /bin/dash (shell POSIX dinámica) | rc=0 |
| python3 + stdlib | print(1) -> 1, rc=0 |
| **git --version** | Anotación de entonces: Git 2.53.0. No consta en el extracto de esa fecha |
| python3 -m http.server | arranca y hace bind; en aquel intento el TCP no llegaba (curl 56). Superado el 16 de diciembre con resolución local |

Hallazgos de red: H-13 (netlink RTM_NEWADDR cuelga al llamante) y H-14 (virtio-net solo
moderno). Detalle en research/network-http.md.

## H-13 resuelto: netlink NEWADDR no cuelga (2026-12-04)

Causa raiz (tres piezas, ver research/network-http.md):
1. Las respuestas de error de netlink llevaban nlmsg_pid=0 (el fixup de pid solo se aplicaba a segmentos Parsed, no a SkippedInvalid), y busybox descarta el ACK y espera para siempre.
2. RTM_NEWADDR ni siquiera se parseaba (caia en SkippedInvalid).
3. AddrAttr::read_from descartaba todos los atributos (solo existia para dumps GETADDR).

| Comprobacion | Antes | Despues |
|---|---|---|
| ip addr add 10.0.2.15/24 (EXCL, duplicada) | cuelgue en recvmsg | rc=2 (EEXIST), sin timeout |
| ip addr add 10.0.2.16/24 (nueva) | cuelgue | rc=0 |
| ip addr show eth0 | 10.0.2.15 hardcodeada | muestra 10.0.2.16 anadida |
| make repro-netlink | FAIL (rc=124 por timeout) | PASS |

Arreglo en patches/0003-netlink-newaddr-ack.patch (8 ficheros). Limitaciones documentadas: una sola CIDR IPv4 por interfaz (reemplaza, no anade en lista), IPv6 NEWADDR -> EAFNOSUPPORT, cambiar el estado del enlace (NEWLINK IFF_UP) -> EOPNOTSUPP, sin notificacion multicast.

## HTTP extremo a extremo sobre virtio-net (2026-12-04 noche)

| Paso | Resultado |
|---|---|
| curl host -> slirp hostfwd -> python (invitado) | **rc=0, HTTP_BODY_OK**, primer intento |
| segundo curl | rc=0 |
| captura filter-dump | handshake completo, FIN graceful, checksums correctos |
| loopback en invitado | servidor+cliente python OK (accept4) |

El fallo anterior (curl 56) era del test, no de la pila: http.server nunca llamaba a listen() en esta base (se quedaba tras el bind, en resolucion/getfqdn), y sin listener la pila responde RST correctamente.

Hallazgo nuevo H-15: bind a INADDR_ANY (0.0.0.0) devuelve EADDRNOTAVAIL en Asterinas; bind a la IP concreta funciona. Pendiente de arreglo en kernel, registrado en TASKS.

## H-15 resuelto: bind a INADDR_ANY funciona (2026-12-04 noche)

El bind wildcard fallaba en tres capas (arreglo en patches/0004, 3 ficheros):
1. lookup_local_iface(0.0.0.0) buscaba la direccion exacta en la tabla local -> EADDRNOTAVAIL. Ahora elige la primera interfaz no-loopback con direccion de la familia.
2. El listener se registraba con clave (0.0.0.0, puerto) pero el SYN entrante se buscaba por (dst, puerto) exacto; fallback a la clave wildcard en poll.rs.
3. smoltcp recibia listen_endpoint con addr=Some(0.0.0.0) y su accepts() solo casa dst==0.0.0.0; ahora, si la direccion es unspecified, se escucha solo por puerto (addr=None).

Validado: servidor python bindeando 0.0.0.0:8000 recibe curl del host (rc=0, HTTP_BODY_OK, primer intento). Limitacion declarada: el puerto wildcard queda registrado solo en la interfaz elegida, no en loopback.
