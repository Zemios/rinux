# H-12 · El intérprete de /init

`make repro-exe` arranca un initramfs mínimo cuyo PID 1 es un script con
shebang `#!/bin/sh`. La prueba monta procfs, lee **/proc/1/exe** y después
**/proc/self/exe**. El primer enlace comprueba qué ELF ejecuta el intérprete
del arranque. El segundo por sí solo podría describir el proceso auxiliar
`readlink`, no a PID 1.

En la base sin el [parche 0002](../../../patches/0002-proc-exe-interpreter.patch),
el enlace registraba `/init`. Al lanzar otro applet BusyBox volvía a entrar
en el mismo script. Esto explicaba el síntoma original de
[H-08](../procfs-sleep/README.md).

En la prueba del 16 de diciembre, ambos enlaces resolvieron a
`/bin/busybox`. Se aceptan las rutas del intérprete del initramfs, nunca
`/init`. La ejecución debe completar los dos controles, sobrevivir y
reportar `RINUX_PROBE_EXIT=0` sin pánico. El host detiene la VM después.
