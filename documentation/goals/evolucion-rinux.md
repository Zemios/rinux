# Rinux · evolución de la rama de trabajo

Esta rama continúa la [conformidad reproducible](conformidad-reproducible.md).
Es la línea de trabajo de Rinux, no una rama que termine al arreglar una
llamada. Las iteraciones se entregan por separado y avanzan con pruebas.
No se fusiona ni se publica una versión desde aquí.

| Frente | Verificado | Próximo paso medible |
|---|---|---|
| Arranque y herramientas | [Consola real](../../tests/evidence/shell-2026-12-16.txt), [initramfs reproducible](../../tests/evidence/initramfs-2026-12-16.txt), dependencias antes de compilación | Repetir el aprovisionamiento desde un host vacío sin instalar fuera del entorno elegido |
| ABI y aplicaciones | [42 casos](../../tests/evidence/conformance-guest-2026-12-16.txt), [tres sondas POSIX](../../tests/evidence/threads-2026-12-16.txt) y [almacenamiento de un objeto Git escrito por Python](../../tests/evidence/git-python-2026-12-16.txt) | Probar más operaciones de Git sin red y seleccionar una primera batería LTP pequeña |
| Almacenamiento virtual | [Ext2 multibloque](../../tests/evidence/storage-multipart-2026-12-16.txt), [ampliación con ceros](../../tests/evidence/storage-resize-2026-12-16.txt) y [renombrado entre directorios](../../tests/evidence/storage-move-2026-12-16.txt) con [reemplazo de destino](../../tests/evidence/storage-replace-2026-12-16.txt) | Dejar almacenamiento como regresión y rotar a la red |
| Red | [ifconfig, netlink y HTTP](../../tests/evidence/ifconfig-compat-2026-12-16.txt) | Probar rutas posteriores al cambio de prefijo y, por separado, cambios reales de flags |
| Proceso | `make verify-full` coordina los frentes desde el mismo checkout | Registrar cada iteración desde una revisión fijada; preservar los límites sin probar |

Un hito se cierra con su prueba y un commit reproducible, no con una
promesa de compatibilidad completa. Sigue el siguiente frente con valor y
con un criterio de salida concreto.

## Consola interactiva

`make shell` usa el kernel local, un initramfs separado y la misma
configuración base de QEMU que las demás pruebas. KVM es opcional; TCG
es el único modo que se volvió a probar. La VM no tiene red ni discos del
anfitrión. `exit` vuelve a PID 1 sin pánico; detén QEMU con Ctrl-A, X.

[`make shell-smoke`](../../tests/evidence/shell-2026-12-16.txt) arrancó el
mismo entorno por PTY, ejecutó `cd /tmp`, escribió y leyó un fichero,
comprobó que procfs es legible y salió con código 0. No se afirma control
de trabajos de terminal. BusyBox indica que aún está desactivado.

## Verificación conjunta

La [ejecución ampliada](../../tests/evidence/verify-full-2026-12-16.txt)
pasó con catorce arranques en un clon publicado. El preflight detectó el
entorno sin curl antes de compilar. Se volvió a comprobar la entrada
`make shell` directamente en una terminal. No hay una release ni pruebas
nuevas en KVM.

## Siguiente rotación

- **ABI.** Preparar una prueba LTP externa y fijada. Empezar por
  [`epoll_wait01`](https://github.com/linux-test-project/ltp/blob/master/testcases/kernel/syscalls/epoll_wait/epoll_wait01.c),
  una sonda de notificaciones sobre descriptores locales. Registrar por
  separado resultado, omisión y bloqueo. No ejecutar toda la batería ni
  copiar código de sus pruebas dentro del kernel.
- **Disco.** Mantener el [movimiento con reemplazo](../../tests/evidence/storage-replace-2026-12-16.txt),
  la persistencia multibloque y la huella de solo lectura como regresiones.
  Una prueba posterior de atomicidad concurrente tiene que medir lo que
  observa otro lector, no inferirlo del estado antes y después.
- **Red.** Verificar que la ruta conectada y el tráfico TCP local siguen la
  dirección y máscara nuevas. Separar eso de los flags de enlace y de la
  salida a Internet. Mantener el forwarding restringido a loopback.
