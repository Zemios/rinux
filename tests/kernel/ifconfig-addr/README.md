# ifconfig · Cambiar una IPv4 existente

`make repro-ifconfig` modifica solo una VM efímera. No toca interfaces del
anfitrión. La prueba usa BusyBox estático, una sonda C y una interfaz virtio
moderna provisionada por el kernel con `10.0.2.15/24`.

La sonda comprueba primero los ioctls de manera independiente. Pone
`10.0.2.18` y exige que la máscara continúe siendo /24. Pone una máscara /25
y comprueba que la dirección se mantiene. Verifica que los cambios de flags
no soportados devuelven un error sin ocultarlo. Con una máscara no contigua,
una interfaz inexistente o sin `CAP_NET_ADMIN`, la configuración debe
quedar igual.

Después, la orden real:

```sh
ifconfig eth0 10.0.2.17 netmask 255.255.255.0 up
```

debe terminar en cero. Los getters por ioctl y `ip addr show eth0` deben
coincidir en `10.0.2.17/24`. Un socket UDP debe poder hacer `bind` a la IP
nueva y no a la inicial. Netlink solo lee en esta sonda; no se usa como
alternativa para escribir. El caso forma parte de `make verify`.

[Antes y después de los dos parches](../../evidence/ifconfig-compat-2026-12-16.txt).
El [parche 0006](../../../patches/0006-ifconfig-ipv4-ioctls.patch) añade
las operaciones de configuración, siguiendo la interfaz de
[netdevice(7)](https://man7.org/linux/man-pages/man7/netdevice.7.html).
El [0007](../../../patches/0007-bind-current-ipv4.patch) comprueba la
titularidad actual de la IP; una entrada de la tabla inicial no basta
para dar por válido un `bind`.

**Límite.** Solo se cambia un CIDR IPv4 existente por interfaz. No se
implementan alias, alta inicial, borrado ni cambios de estado del enlace.
`up` sobre una interfaz ya activa conserva los flags. La actualización
completa de rutas y la conectividad externa no se certifican con esta prueba.
