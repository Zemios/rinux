# Compatibilidad medida de Rinux

**16 de diciembre de 2026.** La [evidencia](tests/evidence/README.md) procede
de ejecuciones en Linux x86-64 y en máquinas virtuales QEMU TCG con el kernel de
[la base fijada](kernel/base.lock). Un caso verde cubre el comportamiento
probado, no todas las variantes de la llamada, aplicación o dispositivo.

| Nivel | Resultado | Límite |
|---|---|---|
| L0, estático | BusyBox, 22 escenarios POSIX y 20 comprobaciones ABI directas | x86-64 LP64, initramfs efímero |
| L1, dinámico | `true`, `echo`, `dash`, Git y Python con glibc | Pruebas puntuales, no paquetes completos ni un gestor de dependencias |
| L2, hilos y sincronización | Tres [pruebas diferenciales POSIX](tests/evidence/threads-2026-12-16.txt) y dos hilos del servidor HTTP | Mutex en contención, señal de condición y timeout monotónico. No es cobertura completa de pthreads o futex |
| L3 y L4 | Sin validar | Navegador y contenedores fuera de este hito |

## Qué comparan los 42 casos

`make conformance` compila una vez la sonda estática, la ejecuta en Linux y
empaqueta **ese mismo fichero** en la ISO del invitado. Cada lado debe cumplir
el [manifiesto completo](tests/conformance/cases.txt), el resumen y los
códigos de salida. Dos fallos iguales no son un acierto. En esta ejecución
ambos dieron **42 PASS, 0 FAIL, 0 SKIP**.

| Grupo | Qué se comprueba |
|---|---|
| [22 escenarios](tests/conformance/syscalls.c) | Ficheros y directorios, PID, fork y espera, pipes, descriptores, memoria anónima, temporizador, señal, tiempo, procfs y estados de error |
| [20 números ABI x86-64](tests/conformance/abi.c) | `openat`, `write`, `lseek`, `read`, `pwrite64`, `pread64`, `fstat`, `ftruncate`, `dup`, `fcntl`, `dup2`, `close`, `mkdir`, `rename`, `getcwd`, `chdir`, `unlink`, `rmdir`, `pipe2`, `poll` |

Los escenarios y las llamadas se solapan. El [inventario](tests/evidence/abi-2026-12-16.json)
cruza los veinte casos directos con el dispatcher de Rinux. Distingue las
llamadas auxiliares vistas entre las marcas de la sonda y los avisos de toda
la VM. Ver una entrada no prueba que cada opción esté implementada. No
extrapolamos estos resultados a LTP, gVisor o al catálogo completo de Linux.

### `rseq` (334)

El invitado avisa de que la llamada no está implementada. La base devuelve
`ENOSYS`; las pruebas de glibc siguen funcionando sin esa optimización. No se
declara soporte. Implementarla requiere coordinar el registro y las
migraciones o interrupciones de secciones críticas con el planificador.

## Arranque y aplicaciones

| Comando | Resultado | Alcance |
|---|---|---|
| `make boot` | PASS | Llega a `RINUX_BOOT_COMPLETE`, no mide estabilidad por sí solo |
| `make stability` | PASS | Un inicio, cuatro montajes (`/proc`, `/sys`, `/dev`, `/tmp`), 12 latidos ordenados y marca final tras 60 s del invitado |
| `make repro-procfs` | PASS | PID 1 sobrevive al montar procfs y dormir 3 s |
| `make repro-exe` | PASS | El intérprete de `/init` se comprueba desde procfs |
| `make dynlink` | PASS | Ejecuta los binarios dinámicos por ruta absoluta. Git 2.47.3 imprime la versión y CPython 3.13.5 devuelve `1`. Además, Python escribe JSON y Git lo almacena y recupera [sin cambiar los bytes](tests/evidence/git-python-2026-12-16.txt). No se prueban clonado remoto ni proyectos Python completos |
| `make test-clock` | 5 PASS, solo host | Reproduce la aserción antigua y verifica la conversión acotada con los módulos Rust de la base. No certifica la calibración del TSC |

## Red IPv4

| Camino | Resultado | Alcance |
|---|---|---|
| `make repro-netlink` | PASS | BusyBox recibe EEXIST para `10.0.2.15/24`, asigna `10.0.2.16/24` y la ve en eth0. La interfaz mantiene un solo CIDR IPv4, no dos simultáneos |
| `make net-http` | PASS | En otra VM comprueba la IP de partida, el loopback TCP y dos GET del host por virtio-net moderno. El servidor de sockets Python en `0.0.0.0:8000` responde 200 y cuerpo exacto en ambas |
| `make net-http-stdlib` | PASS independiente | [CPython sin modificar](tests/evidence/http-stdlib-2026-12-16.txt) recibe dos GET en dos hilos del mismo PID. El anfitrión confirma dos códigos 200 y los dos cuerpos de 13 bytes. Se termina el servidor de forma controlada |
| `make repro-ifconfig` | PASS | El invitado cambia dirección y máscara por ioctl y lee `10.0.2.17/24`. Los controles de permisos, interfaz ausente y máscara no válida dejan el estado intacto. `bind` acepta la IP nueva y rechaza la anterior |

El HTTP usa la dirección inicial. No acredita por sí solo configuración por ioctl,
publicación en Internet ni resolución DNS. El módulo `http.server` se
comprobó en una VM adicional con resolución de nombres por ficheros locales.
El listener comodín usa la interfaz preferida; el loopback se comprueba con
otro socket. Sigue sin validarse el registro en varias interfaces. El fallo
de virtio legacy y la ruta por defecto del [informe de diciembre](research/network-http.md)
no se volvieron a ensayar.

La [evidencia específica de ifconfig](tests/evidence/ifconfig-compat-2026-12-16.txt)
distingue el ENOTTY anterior, la lectura correcta con `bind` aún obsoleto y
el éxito final. Solo se reemplaza un CIDR existente. Los cambios de flags,
la gestión integral de rutas y la conectividad con otros equipos no se afirman.

[`make repro-local-ipv4`](tests/evidence/local-ipv4-2026-12-16.txt) intercambia
bytes y comprueba la dirección del cliente dentro del invitado antes con
`10.0.2.15/24` y después con `10.0.2.17/26`. Está integrado en la suite de
invitado. `make repro-connected-route` queda fuera de ella: la consulta
`ip -4 route show` devuelve `Operation not supported` tanto antes como
después. No se ha certificado la ruta conectada, la salida a Internet
ni el tráfico hacia otro dispositivo.

## Cómo interpretar pruebas antiguas

Los [extractos de diciembre](tests/evidence/README.md) conservan la comparación
de 15 casos del día 3 y las sondas del día 4. La traza dinámica antigua no
incluye Git ni identifica de forma inequívoca el ejecutable de `echo`.
En la nueva se invoca explícitamente `/bin/echo-dyn`, no el builtin de la
shell. El resultado actual no reescribe aquellas ejecuciones.

## Almacenamiento virtual y consola

[Ext2](tests/evidence/storage-resize-2026-12-16.txt) con bloques de 4096
bytes en un disco virtio efímero de 16 MiB. Persistieron tamaños, permisos
y contenido entre dos arranques. Al truncar y volver a ampliar un archivo,
la región ampliada se leyó como ceros tras reiniciar. La segunda VM
rechazó una escritura y desmontó sin cambiar la huella. No se probó
recuperación tras corte, uso de bloques físicos para el rango ampliado
ni hardware físico. [La matriz anterior](tests/evidence/storage-2026-12-16.txt)
registró `EINVAL` para los bloques de 1024 bytes.

[Consola](tests/evidence/shell-2026-12-16.txt) con comandos introducidos por
un PTY y salida limpia de la shell. No se ha certificado control de trabajos.
[Initramfs](tests/evidence/initramfs-2026-12-16.txt) idéntico con los mismos
datos y epoch al cambiar directorio, hora y umask. El build completo no se
declara reproducible bit a bit.
