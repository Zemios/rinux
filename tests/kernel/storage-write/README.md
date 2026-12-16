# Persistencia ext2 en una VM

`make storage-smoke` formatea un **archivo nuevo** de 16 MiB con BusyBox
`mke2fs`. Usa bloques de 4096 bytes, el tamaño que admite la base actual.
No acepta como entrada un disco del anfitrión, una partición ni una imagen
preexistente. No hay red.

La primera máquina monta ext2, escribe un registro, lo renombra, ejecuta
`sync` y desmonta. La segunda arranca con otro initramfs. Solo el mismo
archivo de disco se conserva, esta vez protegido por QEMU como solo lectura.
Monta, lista los ficheros, debe rechazar una escritura, verifica los bytes
del registro y desmonta sin errores. El anfitrión exige que el SHA256
después de la escritura sea distinto al inicial y que **no cambie** en
la máquina de solo lectura.

## Datos y metadatos entre arranques

Además del registro, el primer arranque escribe archivos binarios de 0, 1,
4095, 4096 y 4097 bytes para cubrir los dos lados de un bloque. Un sexto
archivo crece en tres partes hasta 65 553 bytes. Se abre de nuevo para
anexar la segunda y la tercera. Después, `dd` sobrescribe diez bytes
desde el desplazamiento 49 149 sin truncar. Tres bytes quedan en el último
bloque directo y siete en el primero direccionado indirectamente. Se fijan
los permisos en `0640`.

La segunda VM compara los archivos completos con referencias generadas
por el anfitrión en su initramfs, **no** leídas del disco de prueba. Comprueba
también el tamaño de cada archivo y los permisos del que se escribió por
partes. Una traza antigua sin estos marcadores ya no es suficiente para
aprobar la prueba actual. [Resultados y huellas](../../evidence/storage-multipart-2026-12-16.txt).

## Truncado y ampliación

Un archivo separado se llena con un byte no nulo repetido. Se reduce de
65 553 a 49 149 bytes y vuelve a ampliarse hasta el tamaño original. Se
comprueba el tamaño tras cada operación. La segunda VM lee los 49 149
bytes originales y comprueba los 16 404 bytes a cero del rango ampliado.
La imagen no cambia durante la lectura. No se mide si esos ceros ocupan
bloques físicos. [Resultados y huellas](../../evidence/storage-resize-2026-12-16.txt).

## Renombrado entre directorios

Se mueve un archivo de 4097 bytes de `inbox` a `archive` con `mv` en la
misma imagen ext2. Se mantiene abierto un descriptor del origen durante
el movimiento. El destino debe conservar el número de inodo, el tamaño
y los permisos 0604, y el descriptor anterior debe leer el contenido
original. Así una copia seguida de borrado no puede pasar por reutilizar
un inodo ya liberado.

La segunda VM comprueba que sigue existiendo el directorio de origen,
pero no la ruta antigua. Compara los bytes y los permisos del único
destino, y la huella de la imagen no cambia.
[Resultados y huellas](../../evidence/storage-move-2026-12-16.txt).

## Renombrado sobre un destino existente

El origen contiene 4097 bytes y tiene modo 0640. El destino inicial,
de 4095 bytes y modo 0600, se abre antes del movimiento. Tras el
movimiento el nombre debe resolver al inodo, modo y bytes del origen,
pero el descriptor anterior debe seguir leyendo íntegro el destino
antiguo. Tras arrancar la segunda VM, el origen no existe y el nombre
del destino conserva los nuevos bytes y permisos. La lectura no
cambia la huella de la imagen. No se prueba la atomicidad frente a
lectores concurrentes. [Resultados y huellas](../../evidence/storage-replace-2026-12-16.txt).

## Alcance

El [extracto](../../evidence/storage-2026-12-16.txt) conserva dos límites.
Un filesystem con bloques de 1 KiB recibió `EINVAL`. El filesystem de
4 KiB anterior al [parche 0008](../../../patches/0008-ext2-preserve-readonly-atime.patch)
leyó los bytes correctos pero ensució los inodos al actualizar sus tiempos
de acceso. El desmontaje intentaba escribir y devolvía `EIO`.
Ahora las lecturas sobre ext2 montado como solo lectura no generan esa
actualización.

La prueba no certifica ext4, journal, recuperación tras corte brusco,
NVMe físico, particiones, rendimiento ni semántica general de remonte.
