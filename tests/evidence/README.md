# Evidencia de Rinux

## Verificación ampliada del 16 de diciembre

[`make verify-full`](verify-full-2026-12-16.txt) terminó con código 0
desde un clon nuevo de [6505778](https://github.com/Zemios/rinux/commit/650577865d95a3e4f9a89a279d20cc7651097258).
Incluye catorce arranques TCG, 42 casos de la comparación original, tres de
sincronización POSIX, 22 tests del verificador, cinco del reloj y un
initramfs repetible. Se verificaron también los ocho parches en una copia
sin preparar y los ficheros coinciden con los del kernel compilado.

Se reutilizaron dependencias y caché de Cargo. No se certifica un
aprovisionamiento desde un host vacío. El disco ext2 era un archivo
efímero del runner, no un dispositivo físico del anfitrión.

[La repetición con el truncado ext2](verify-resize-full-2026-12-16.txt)
pasó también los catorce arranques TCG, con 25 tests del verificador.

## Consola, empaquetado, almacenamiento y POSIX

- [Consola](shell-2026-12-16.txt). Comandos enviados al prompt real en QEMU y salida sin pánico.
- [Initramfs](initramfs-2026-12-16.txt). Huella idéntica en dos builds y distinta al cambiar el modo.
- [Ext2](storage-2026-12-16.txt). Persistencia entre dos VMs. Se midió el límite de tamaño de bloque y el fallo de desmontaje antes del parche 0008.
- [Ext2 multibloque](storage-multipart-2026-12-16.txt). Seis tamaños, escrituras por partes y permisos tras reiniciar.
- [Truncado ext2](storage-resize-2026-12-16.txt). El prefijo se conserva y los 16 404 bytes de la región ampliada quedan a cero tras reiniciar.
- [Renombrado ext2](storage-move-2026-12-16.txt). El movimiento conserva el inodo y un descriptor abierto. Tras reiniciar, solo existe el destino y conserva 4097 bytes y modo 0604.
- [Reemplazo ext2](storage-replace-2026-12-16.txt). El nombre da acceso al archivo nuevo y el descriptor anterior sigue leyendo el antiguo. El nuevo persiste tras reiniciar.
- [Hilos POSIX](threads-2026-12-16.txt). Tres casos con un mismo binario estático en Linux y Rinux.
- [Aplicaciones](git-python-2026-12-16.txt). Git y Python intercambian un objeto real con el mismo identificador que en Linux.

`make verify-full` añade estas comprobaciones y el servidor estándar de
CPython a la suite base. No prueba automáticamente hardware, recuperación
tras corte ni la totalidad del ABI.

## Ampliación del 16 de diciembre de 2026 · configuración IPv4

[Comparación de ifconfig y bind](ifconfig-compat-2026-12-16.txt).
En un clon de [ecbf0f1](https://github.com/Zemios/rinux/commit/ecbf0f1c493abba8f534678219ef2a41b002892d) se reconstruyó el kernel con los siete parches
y el mismo entorno local. La suite `RINUX_ACCEL=tcg make verify` terminó con
código 0 y nueve arranques de QEMU. Se añadió `make repro-ifconfig`: dirección,
máscara, permisos, lectura posterior y bind a `10.0.2.17`. Las transiciones
reales de enlace y la actualización integral de rutas quedan pendientes.

## Cambios IPv4 con TCP local

[La prueba de TCP y el diagnóstico de rutas](local-ipv4-2026-12-16.txt)
separan dos resultados. El intercambio a la propia dirección funciona
antes y después del cambio de dirección y máscara. Consultar el volcado
de rutas devuelve `Operation not supported` en ambos estados.

## Primera ejecución del 16 de diciembre de 2026

El clon limpio de [56d0fba](https://github.com/Zemios/rinux/commit/56d0fbabc05f126b730941484f38371d6c150b66)
se verificó con las herramientas y repositorios externos ya provisionados.
La compilación reutilizó la caché local de Cargo. No se instaló software a
nivel del sistema ni se probó `make setup` desde una máquina vacía.

| Evidencia | Resultado y alcance |
|---|---|
| [Reloj](clock-2026-12-16.txt) | Dos pánicos previos, cinco pruebas de host y arranques posteriores. Las frecuencias altas se reprodujeron en la prueba Rust, no se forzaron en QEMU |
| [Linux](conformance-linux-2026-12-16.txt) y [Rinux](conformance-guest-2026-12-16.txt) | 42/42 por lado, sin fallos ni omisiones. El primer fichero es la salida nativa. El segundo contiene solo las líneas de protocolo del puerto serie, sin ANSI y con LF |
| [Inventario ABI](abi-2026-12-16.json) | 20 números directos, otras entradas observadas y avisos sin implementar. SHA256 de las cuatro entradas del runner y de los logs originales, no del extracto filtrado |
| [Invitados QEMU](guests-2026-12-16.txt) | Arranque, estabilidad, dos pruebas de procfs, glibc, netlink y dos peticiones HTTP. PID 1 se volvió a probar directamente en [d4a1afc](https://github.com/Zemios/rinux/commit/d4a1afcc57ec027268796ea93fed52a50b598cc1) |
| [Servidor estándar](http-stdlib-2026-12-16.txt) | Prueba independiente posterior. El módulo `http.server` de Python 3.13.5 recibió dos solicitudes HTTP en dos hilos del mismo proceso. Sin DNS externo |
| [ifconfig](ifconfig-2026-12-16.txt) | **Fallo histórico**. La base anterior devolvió ENOTTY. No se cuenta como PASS |

Host Debian x86-64, Linux 6.18.64, GCC 14.2.0, glibc 2.41, BusyBox
estático 1.37.0, Git del invitado 2.47.3 y Python 3.13.5. Kernel compilado
con `nightly-2026-11-16` (`rustc 1.102.0-nightly 5f4effd57`) y
`cargo-osdk 0.19.0` de la base. QEMU 10.0.13, máquina q35, un vCPU,
2 GiB de RAM, TCG, OVMF y GRUB UEFI. No hay prueba nueva con KVM.

### Repetir la verificación

Tras preparar la [base y herramientas](../../README.md#quick-start):

```bash
make verify-host
RINUX_ACCEL=tcg RINUX_TIMEOUT=900 make verify
make state
```

La primera orden no necesita el kernel de Rinux y **omite el invitado**. La segunda incluye
`make ci`, las pruebas del verificador, la referencia nativa y las sondas
del invitado, incluida la regresión de ifconfig en la versión con 0006 y
0007. La orden de cambio de IP se ejecuta únicamente dentro de la VM efímera.

La prueba posterior del [servidor estándar de CPython](../kernel/net-http-stdlib/README.md)
se ejecutó con el mismo kernel y otro initramfs. No se cuenta entre los ocho
arranques de la primera ejecución integrada ni entre los nueve de la ampliación.

```bash
RINUX_ACCEL=tcg RINUX_HTTP_PORT=18002 RINUX_TIMEOUT=900 make net-http-stdlib
```

En una instalación local se pueden indicar los dos checkouts con `RINUX_BASE`
y `VDSO_LIBRARY_DIR`, la ruta del binario con `RINUX_BUSYBOX`, el directorio
de firmware mediante `RINUX_OVMF_DIR`, el de módulos GRUB x86_64-efi mediante
`RINUX_GRUB_DIR` y los directorios de datos de QEMU, separados por dos puntos,
mediante `RINUX_QEMU_DATA`. Esas fueron las sustituciones de esta ejecución.
No se necesitan variables de ruta si las herramientas y los datos están en
las ubicaciones predeterminadas.

Cada sonda crea un directorio distinto en `tests/artifacts/` que el runner
muestra al iniciar. Elige explícitamente la ruta de **esa** ejecución de
`make conformance` (también aparece durante `make verify`) para el inventario.
No se selecciona automáticamente el último resultado verde.

```bash
python3 -B scripts/abi_report.py tests/artifacts/conformance.XXXXXXXX
python3 -B scripts/check_results.py reference tests/evidence/conformance-linux-2026-12-16.txt
python3 -B scripts/check_results.py conformance tests/evidence/conformance-guest-2026-12-16.txt
```

El [inventario](../../scripts/abi_report.py) se añadió en
[dbb8a89](https://github.com/Zemios/rinux/commit/dbb8a8967ec51efc777a4ea7cc6c0dd45cef43bb)
y se ejecutó sobre los logs completos del clon. Las dos órdenes restantes
solo comprueban los extractos, no arrancan una VM. La validación integrada
original incluía 16 tests del runner. Los 4 añadidos con el inventario elevan
el total a 20 y se volvieron a ejecutar por separado. Cuatro referencias
nativas en paralelo generaron la misma huella de la sonda en directorios
diferentes. Los tiempos, los logs y los metadatos de cada ISO pueden variar;
las huellas identifican los ficheros de cada ejecución, no una garantía de
reproducibilidad bit a bit.

## Extractos anteriores

| Fecha | Prueba | Lo que recoge el fichero |
|---|---|---|
| 30 nov | [Arranque KVM](boot-2026-11-30.txt) | Marcador y shell; el extracto no muestra 60 segundos de estabilidad |
| 3 dic | [Primera](conformance-20261203-1815.txt) y [segunda](conformance-20261203-1816.txt) comparación | 15 casos por ejecución |
| 4 dic | [glibc](dynlink-2026-12-04.txt) | true, salida de echo, dash y Python. No consta Git ni se distingue el builtin de echo en ese extracto |
| 4 dic | [Netlink](netlink-newaddr-2026-12-04.txt) | Duplicado, asignación de otra IPv4 y lectura posterior |
| 4 dic | [HTTP](net-http-2026-12-04.txt) y [bind comodín](wildcard-bind-2026-12-04.txt) | Dos respuestas con un servidor de sockets, no soporte general de todas las interfaces |
