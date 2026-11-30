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
