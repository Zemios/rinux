# Hallazgos operativos al construir Asterinas en este entorno

Fecha: 2026-11-30 · Entorno: WSL2 Ubuntu, QEMU 10.2.1, KVM, OVMF 4M, toolchain del pin del proyecto.

Estos hallazgos son **evidencia ejecutada**, no lectura de documentación. Cada uno incluye el
síntoma exacto y la causa raíz identificada.

## H-01 — Falla el arranque directo con `-kernel` (multiboot2)

- **Síntoma:** `qemu-system-x86_64: Cannot load x86-64 image, give a 32bit one.`
- **Causa:** QEMU implementa Multiboot **v1**, que exige ELF de 32 bits. El kernel de Asterinas es
  ELF64 con cabecera multiboot2. QEMU no implementa multiboot2.
- **Consecuencia:** el camino directo debe ser GRUB (multiboot2) o PVH.

## H-02 — PVH arranca pero no llega a espacio de usuario

- **Cómo:** `cargo osdk build --features pvh_boot` genera una nota `.note.Xen` (tipo 0x12,
  `XEN_ELFNOTE_PHYS32_ENTRY`). QEMU la acepta (`Booting from ROM..`).
- **Síntoma:** sin salida por serie ni por `hvc0`; GDB muestra la CPU en
  `x86_64::instructions::hlt` (idle del BSP).
- **Interpretación:** el kernel entra en el idle loop sin llegar a inicializar consola ni init:
  el camino PVH no está completo en x86 (se usa en microvm/RISC-V/LoongArch).

## H-03 — `linux-efi-handover64` no cambia el binario

- `--config grub.boot_protocol="linux-efi-handover64"` solo cambia la config de GRUB; el artefacto
  sigue siendo el ELF multiboot2. Con `linux`/`linuxefi` GRUB responde
  `invalid magic number` (espera un bzImage).
- **Nota:** `linuxefi` no existe en GRUB 2.14; el comando es `linux`.

## H-04 — GRUB EFI aborta con "no suitable video mode found"

- **Síntoma:** tras `RINUX_GRUB_START`, GRUB emite
  `WARNING: no console will be available to OS` + `error: no suitable video mode found`.
- **Causa:** con `terminal_output serial` GRUB no inicializa el subsistema de vídeo, y el cargador
  multiboot2 intenta fijar un modo gráfico.
- **Mitigación aplicada:** `insmod all_video` antes de `multiboot2`. El error de vídeo desaparece
  y el kernel arranca (ver H-06). Queda el aviso, que es inocuo en modo headless.

## H-05 — **BUG de Asterinas:** el parser de componentes rompe si la ruta del repo contiene `src/`

- **Síntoma:** pánico temprano tras "OSTD initialized. Preparing components.":
  `NotIncludeAllComponent("/home/atton")` en `kernel/core/src/init.rs:26`.
- **Causa raíz (código):** `kernel/libs/comp-sys/component/src/lib.rs` (~línea 180) calcula la
  clave del componente con:
  `str.trim_end_matches(&str[str.find("src/").unwrap()..])`
  Es decir, **corta en la primera aparición de `src/` en toda la ruta**. Si el repo está en
  `/home/atton/src/asterinas/...`, la primera aparición es la del home y la clave queda
  `/home/atton` → ningún componente coincide.
- **Por qué no lo ven ellos:** su imagen Docker compila en `/root/asterinas` (sin `src/`).
- **Workaround:** clonar/compilar en una ruta sin `src/` (usamos `/home/atton/asterinas`).
- **Fix correcto (para nuestro fork):** usar `rsplit_once("/src/")` o comparar con la ruta del
  workspace (`CARGO_MANIFEST_DIR`) en lugar de la primera ocurrencia.
- **Mérito:** candidato a PR upstream (bug real, reproducible, arreglo de 2 líneas).

## H-06 — El kernel arranca y llega a inicializar OSTD

Con el workaround de H-05 y `earlycon` en la cmdline, la consola serie muestra la secuencia
completa de inicialización (allocator de frames, page tables, x2APIC, IOAPIC, TSC 4,69 GHz,
APIC TSC-deadline, ACPI, detección de QEMU, isa-debug-exit). Es la primera evidencia de arranque
real del proyecto.

## H-07 — `earlycon` es obligatorio para ver salida temprana

Sin `earlycon` en la línea de comandos no hay salida por serie hasta muy tarde (parece un cuelgue;
en realidad el kernel está en idle). Con `earlycon` se ve todo desde el allocator.

## H-08 — Montar `procfs` (y `sysfs`) mata al proceso llamante

- **Síntoma:** `mount -t proc proc /proc` devuelve **0**, y el proceso (incluido PID 1) muere poco
  después. El kernel respawnea init, produciendo un bucle de arranque que parece "el init se
  reinicia solo".
- **Evidencia (matriz de 3 arranques, `tests/artifacts/mount-matrix`):**

  | Caso | Resultado |
  |---|---|
  | solo `devtmpfs` | **estable**: 5/5 latidos, 1 solo init |
  | solo `procfs` | rc=0, luego el proceso muere y el kernel respawnea init (119 reinicios en 40 s) |
  | `devtmpfs` + `procfs` | ambos rc=0, muerte tras el primer latido (172 reinicios en 40 s) |

- **Aislamiento (2026-12-03, controles adicionales):**

  | Caso | Resultado |
  |---|---|
  | `sleep` sin montar nada | sobrevive |
  | `mount -t tmpfs` + `sleep` | sobrevive |
  | `mount -t proc` + bucle de builtins (sin dormir) | sobrevive |
  | `mount -t proc` + `fork`/`exec` sin dormir | sobrevive |
  | `mount -t proc` + `sleep` | **muere** (85 re-inicios de init en 25 s) |

  Es decir: no es el montaje, ni el `fork`, ni el temporizador por separado. Es la combinación
  **procfs montado + proceso bloqueado en un temporizador**.
- **Estado:** reproducido de forma determinista y convertido en test permanente
  (`tests/kernel/procfs-sleep/`, `make repro-procfs`). Sin causa raíz localizada: el kernel mata al
  proceso sin emitir mensaje, ni siquiera con `loglevel=debug`. Hipótesis de trabajo (no confirmada):
  camino de expiración/despertar del temporizador tocando estructuras de procfs por PID
  (`kernel/core/src/process/pid_table.rs`) o `ManagedTimeout` en `syscall/nanosleep.rs`.
- **Impacto en Rinux:** el init funciona y es estable sin `/proc`, pero sin `/proc` no hay
  herramientas estándar (`ps`, `top`, lecturas de `/proc/self`), ni LTP completo.
- **Decisión:** el init no monta `procfs`/ `sysfs` hasta que esto esté resuelto; se registra como
  tarea de kernel (TASKS P0) y no se disimula con un `sleep` que oculte el fallo.

## H-09 — El init debe aislar operaciones potencialmente fatales

Patrón adoptado en `boot/initramfs/init`: cada montaje se ejecuta en un subproceso y se comprueba
el código de salida (incluido 139 = muerte por señal), de modo que un fallo del kernel no derribe a
PID 1. Resultado verificado: **12/12 latidos en 60 s y cero reinicios** (`RINUX_STABLE_60S`).

## H-10 — El parche 0001 elimina el bug H-05 (validado A/B)

- **A (antes):** base en `/home/atton/src/asterinas` sin parche → pánico
  `NotIncludeAllComponent("/home/atton")`, sin arranque.
- **B (después):** mismo árbol, mismo commit, con `patches/0001-component-path.patch` aplicado →
  compila, arranca y alcanza el marcador: `RINUX_BOOT_COMPLETE`, 12/12 latidos,
  0 ocurrencias de `NotIncludeAllComponent`.
- **Prueba complementaria:** `cargo test -p component` en la base parcheada → 1 doctest, 0 fallos.
- **Conclusión:** el parche sustituye el workaround (clonar fuera de `src/`) por una corrección
  real. Las rutas de los desarrolladores dejan de importar.

## H-11 — La muerte es asíncrona y no depende de la duración del sleep

- Con sleep 20 el proceso muere igual de rápido que con sleep 3: el temporizador no es el
  disparador, es solo el momento en que el fallo se hace visible.
- mount -t tmpfs dos veces: sobrevive. mount -t proc una o dos veces: muere.
- Traza de PIDs (P1_pid=$$ / mount / P2_pid=$$ / sleep / P3_pid=$$): PID 1 imprime P1 y P2 y
  desaparece; los siguientes (3, 4, 5...) mueren antes de P2, o sea, en el montaje o justo después.
- Interpretación: el fallo está en algo que ocurre tras montar procfs (retorno del sys_mount,
  liberación de rutas, o la siguiente entrada a espacio de usuario). Es una carrera: a veces el
  proceso alcanza a imprimir una línea más.
- Revertir 4fc1c01 ("Simplify code in sleep-related syscalls") no lo arregla (85 reinicios).
  Descartado como causa.

## H-12 — CAUSA RAÍZ de H-08: /proc/pid/exe devuelve el script, no el intérprete

**Estado: identificada, corregida en `patches/0002-proc-exe-interpreter.patch` y validada.**

| Comprobación | Antes | Después |
|---|---|---|
| `readlink /proc/self/exe` (init) | `/init` | `/bin/busybox` |
| Repro `tests/kernel/proc-self-exe` | `EXE_BUG_PRESENTE` | `EXE_OK` |
| Repro `tests/kernel/procfs-sleep` | 142 reinicios de init | `SURVIVED`, 0 reinicios |

### Síntoma mínimo

Con procfs montado:

    $ readlink /proc/self/exe
    /init          <- el proceso es /bin/sh ejecutando el script /init

En Linux la respuesta correcta es el **intérprete** (/bin/sh), no el script. Verificado en
tests/kernel/proc-self-exe.

### Mecanismo completo (por qué el init entra en bucle)

1. BusyBox despacha sus applets ejecutando su propio binario vía `execve("/proc/self/exe")`.
2. Con procfs montado, esa ruta resuelve al script `/init` en vez de a `/bin/sh`.
3. El kernel ve un shebang y lanza `/bin/sh /init` → el script de init vuelve a empezar.
4. Esa nueva generación vuelve a montar procfs y a lanzar applets → bucle, con PIDs crecientes.
5. Sin procfs montado, `/proc/self/exe` no existe: busybox usa su ruta normal y todo funciona.
   Eso explica por qué el fallo parecía depender de `sleep` y del temporizador: era la primera
   applet externa que se ejecutaba tras el montaje.

### Evidencia

- Traza del kernel instrumentada (`execve` con ruta):
  `RINUX_TRACE execve path=/proc/self/exe` repetido una vez por generación, seguido de
  `SYS_MOUNT` y de `exit_internal group=true code=0`.
- `readlink /proc/self/exe` → `/init` (antes del montaje: rc=1, no existe; después: `/init`).
- `ls -l /proc/self/exe` → `/proc/self/exe -> /init`.

### Localización en el código

| Pieza | Fichero | Qué hace |
|---|---|---|
| Enlace `exe` | `kernel/core/src/fs/fs_impls/procfs/pid/task/exe.rs:40` | usa `vmar.process_vm().executable_path()` |
| Origen del dato (exec normal) | `kernel/core/src/process/execve.rs:62` | `let executable_path = executable.path().clone();` ← la ruta del script |
| Origen del dato (init) | `kernel/core/src/process/process/init_proc.rs:66` | `ProcessVm::new(executable_path.clone())` antes de resolver el shebang |
| Dato correcto disponible | `program_loader/mod.rs:196` | `ProgramToLoad::elf_path()` devuelve el ELF realmente cargado (el intérprete) |

### Arreglo propuesto

- **exec normal:** en `process/execve.rs`, construir el `ProcessVm` con
  `program_to_load.elf_path().clone()` en lugar de `executable.path()`. Una línea.
- **init:** el `ProcessVm` se crea antes de resolver el shebang en `create_init_process`; hay que
  fijar la ruta tras `ProgramToLoad::from_executable` (añadir un setter en `ProcessVm`, o mover la
  creación del `ProcessVm` después de resolver el programa).
- **Alternativa autocontenida:** resolver el shebang al leer el enlace en `exe.rs` (abre la ruta y
  devuelve el intérprete). Arregla ambos casos sin tocar `ProcessVm`, a costa de trabajo en cada
  `readlink`.

### Por qué esto cierra H-08

H-08 (`procfs + sleep mata al proceso`) era el síntoma visible de este bug: el "proceso que moría"
era cada nueva generación de init re-ejecutada por `/proc/self/exe`. Con la resolución correcta,
busybox ejecuta el applet `sleep` real y el bucle desaparece.

### Impacto en compatibilidad

Cualquier programa que use `/proc/self/exe` para re-ejecutarse (busybox, shells, `appimage`,
`nix`, runtimes de lenguajes) se rompe igual. Es un fallo de compatibilidad POSIX de primer nivel.
