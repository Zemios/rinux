# Rinux · evolución de la rama de trabajo

Esta rama continúa la [conformidad reproducible](conformidad-reproducible.md).
Es la línea de trabajo de Rinux, no una rama que termine al arreglar una
llamada. Las iteraciones se entregan por separado y avanzan con pruebas.
No se fusiona ni se publica una versión desde aquí.

| Frente | Próximo resultado que debe poder observarse |
|---|---|
| Arranque y herramientas | `make shell` fuera del equipo original y una prueba sobre su consola real; imágenes reproducibles con la misma entrada |
| ABI y aplicaciones | Sonda diferencial de mutex, condición y timeout; Git y Python intercambiando datos reales, no solo arrancando |
| Almacenamiento virtual | Escribir en un disco efímero, desmontar y leer los mismos bytes tras reiniciar. No tocar discos del anfitrión |
| Red | Mantener verdes ifconfig, netlink y ambos servidores HTTP. Verificar por separado los cambios reales de enlace y rutas |
| Proceso | Registrar comandos, versiones y huellas. Un fallo o un caso no probado no se registra como PASS |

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
