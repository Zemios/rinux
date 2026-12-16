# ifconfig · Cambio de dirección IPv4

`make repro-ifconfig` ejecuta un cambio de dirección exclusivamente dentro de
una VM efímera. No necesita permisos para cambiar la red del anfitrión.
El invitado intenta usar `ifconfig eth0 10.0.2.17 netmask 255.255.255.0 up`,
no la dirección `10.0.2.15` que ya trae QEMU. El control de tiempo es de cinco
segundos. Si la orden devuelve cero, `ip addr show eth0` debe confirmar la
dirección y máscara nuevas.

**Falla en esta base** con [SIOCSIFADDR y código 1](../../evidence/ifconfig-2026-12-16.txt).
La ruta de [ioctl IPv4 de la revisión fijada](https://github.com/asterinas/asterinas/blob/8c3943b217c97c05123b1af301f660cfa380e557/kernel/core/src/net/socket/ip/ioctl.rs)
incluye consultas como `SIOCGIFADDR`, no la operación de escritura.
La primera operación fallida impide concluir nada sobre el resultado de las
siguientes. No se convierte el error en un éxito ni se sustituye la orden por
[netlink](../netlink-newaddr/README.md).

El diagnóstico queda fuera de `make verify` hasta que exista soporte. Para
integrarlo hay que verificar los permisos correctos, las operaciones de
dirección, máscara y enlace, los errores sin mutación y la lectura posterior.
