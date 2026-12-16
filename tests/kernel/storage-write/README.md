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

El [extracto](../../evidence/storage-2026-12-16.txt) conserva dos límites.
Un filesystem con bloques de 1 KiB recibió `EINVAL`. El filesystem de
4 KiB anterior al [parche 0008](../../../patches/0008-ext2-preserve-readonly-atime.patch)
leyó los bytes correctos pero ensució los inodos al actualizar sus tiempos
de acceso. El desmontaje intentaba escribir y devolvía `EIO`.
Ahora las lecturas sobre ext2 montado como solo lectura no generan esa
actualización.

La prueba no certifica ext4, journal, recuperación tras corte brusco,
NVMe físico, particiones, rendimiento ni semántica general de remonte.
