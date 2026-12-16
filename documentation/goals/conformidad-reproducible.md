# Goal · Una puerta de conformidad reproducible para Rinux

Partimos de `3d5b62e`. La fase 3 del [roadmap](../../ROADMAP.md) necesita
distinguir una referencia Linux, una medición en Rinux y un extracto antiguo.
Comparar solo los nombres que aparezcan en dos logs puede aprobar dos fallos
idénticos o incluso dos ejecuciones vacías.

## Condiciones de cierre de esta iteración

1. Ejecutar en Linux, desde un clon limpio, la sonda estática con al menos
   20 **casos** identificados y sin rutas compartidas de escritura. Cada caso
   comprueba semántica observable. No se cuenta una prueba como una syscall.
2. Usar el mismo binario y manifiesto en el camino diferencial de QEMU.
   Rechazar omisiones, duplicados, resultados desconocidos, fallos coincidentes,
   resúmenes inconsistentes, salidas no nulas y ejecuciones truncadas.
3. Probar automáticamente tanto los casos válidos como los negativos del
   verificador. Distinguir las pruebas de este código de los resultados del
   sistema operativo. Si faltan herramientas o el kernel, el camino de invitado
   debe bloquearse explícitamente, nunca devolver un éxito.
4. Revisar los caminos de glibc, netlink y HTTP, los extractos versionados y
   el estado de los parches upstream, sin cambiar esos proyectos. Corregir
   falsos positivos del runner y dejar comandos reproducibles.
5. Publicar evidencias de lo que se pudo ejecutar, límites y próximo hito en
   [PROJECT_STATE](../../PROJECT_STATE.md), [matriz](../../COMPATIBILITY.md) y
   [README](../../README.md). Conservar los extractos anteriores con su fecha.

## Validación adicional en el invitado real

Recompilar la base fijada con sus parches, arrancar en QEMU y obtener todos
los casos en verde en ambas máquinas, junto con glibc, netlink y dos peticiones
HTTP correctas. Guardar comandos, versión y huellas de los artefactos.
Ni la referencia nativa ni el análisis de registros antiguos sustituyen esta
validación. No se certifican escritorio, hardware físico ni paridad Linux.

## Resultado del 16 de diciembre

Cumplidos los cinco criterios y la verificación adicional en QEMU TCG.
[Salidas de Linux y Rinux, inventario ABI, regresiones y alcance](../../tests/evidence/README.md).
La prueba de HTTP ya no atribuye la IP inicial a `ifconfig`.
La continuación de este Goal separa el fallo
real del ioctl del camino netlink que sí se ha medido.

## Continuación del 16 de diciembre · dirección y máscara IPv4 desde ifconfig

Sobre `cca36a0`, `make repro-ifconfig` volvió a terminar con código no nulo
en QEMU TCG. La interfaz ya tenía `10.0.2.15/24`. BusyBox intentó poner
`10.0.2.17/24` y recibió `SIOCSIFADDR: Inappropriate ioctl for device`.

**Resultado exigido.** Configurar la IPv4 de una interfaz ya provisionada,
sin caer en netlink para hacer el cambio. Comprobar dirección y máscara
por separado y cambiar ambas con BusyBox. Leer de vuelta `10.0.2.17/24`
por ioctl y netlink. Una orden `up` sobre una interfaz ya levantada puede
ser idempotente; un cambio de flags no implementado debe dar un error
explícito, nunca simular una bajada.

- Usar las operaciones y estructuras definidas por las [cabeceras Linux](https://github.com/torvalds/linux/blob/master/include/uapi/linux/sockios.h),
  no su implementación.
- Exigir `CAP_NET_ADMIN`. Probar que una petición sin esa capacidad, otra que
  señala una interfaz inexistente y una máscara no representable no alteran
  la interfaz. Toda comprobación que cambia la red ocurre en una VM local.
- Incorporar el caso a `make verify` solo tras pasar, manteniendo verdes
  los 42 casos de conformidad, estabilidad, glibc, netlink y HTTP.
- Documentar el límite de un CIDR por interfaz, flags inmutables y las rutas
  que no se han probado. La evidencia no acredita paridad Linux ni hardware.

La referencia de comportamiento es [netdevice(7)](https://man7.org/linux/man-pages/man7/netdevice.7.html).

**Resultado de la continuación.** En el clon [ecbf0f1](https://github.com/Zemios/rinux/commit/ecbf0f1c493abba8f534678219ef2a41b002892d) pasó la
suite integrada con `make repro-ifconfig`. El parche 0006 permitió cambiar y
leer dirección y máscara; el 0007 hizo que `bind` usara la dirección
actual. Se conservaron los [resultados anteriores y nuevos](../../tests/evidence/ifconfig-compat-2026-12-16.txt).
El [siguiente hito](../../PROJECT_STATE.md#próximo-hito--sincronización-posix-reproducible)
traslada el método diferencial a hilos, mutex y condiciones.
