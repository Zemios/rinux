# H-13 · Respuesta de RTM_NEWADDR

`make repro-netlink` levanta una VM con virtio-net moderno. La interfaz
`eth0` ya tiene `10.0.2.15/24`. El test debe obtener una respuesta de
duplicado, asignar otra dirección y poder leerla. Cada operación con `ip`
tiene un límite de cinco segundos en el invitado.

```text
REPRO_START
ip: RTNETLINK answers: File exists
ip_add_rc=2
REPRO_DUPLICATE=EEXIST
REPRO_ADD_RC=0
REPRO_SHOW_RC=0
REPRO_ADDRESS_OK
REPRO_SURVIVED
RINUX_PROBE_EXIT=0
```

Antes del [parche 0003](../../../patches/0003-netlink-newaddr-ack.patch),
BusyBox podía quedarse esperando el ACK. Imprimir solo `REPRO_SURVIVED`
después de un timeout no es una prueba de éxito. Ahora se exige observar
`10.0.2.16/24` en la respuesta a `ip addr show eth0`. La interfaz conserva
un CIDR IPv4, no se afirma que la dirección anterior siga configurada.

**Esto no prueba los ioctls de ifconfig.** La IP que también se veía en la
primera prueba HTTP era la que traía el dispositivo. Para comprobar un cambio
con otra interfaz de programación se usa [make repro-ifconfig](../ifconfig-addr/README.md).
[Resultados y comandos](../../evidence/README.md).
