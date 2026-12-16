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
El [siguiente objetivo](../../PROJECT_STATE.md#próximo-hito) separa el fallo
real del ioctl del camino netlink que sí se ha medido.
