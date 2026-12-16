# Red y HTTP sobre Rinux (2026-12-04)

> **Nota del 16 de diciembre.** Esta bitácora recoge intentos sucesivos.
> Los [resultados actuales](../COMPATIBILITY.md) separan HTTP sobre la IP
> inicial, cambio de dirección por netlink y cambio por ioctl. Este último
> fallaba antes de los parches 0006 y 0007; ahora se verifica de forma
> independiente. Los intentos del día 4 no son la salida del runner actual.

## Lo que funciona

| Paso | Resultado | Evidencia |
|---|---|---|
| Dispositivo virtio-net detectado | **sí** (solo virtio moderno) | `2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> link/ether 52:54:00:12:34:56» |
| Ver la IP inicial (no acredita escritura por ioctl) | sí | `inet addr:10.0.2.15 Bcast:10.0.2.255 Mask:255.255.255.0» |
| Subir el enlace | sí | `ip link set eth0 up» → rc=0 |
| Python http.server arranca y hace bind | **sí** | `HTTP_SERVER_UP» a los 14 s; SYS_BIND + SYS_GETSOCKNAME |

## Lo que falla (puntos exactos)

| Paso | Síntoma | Causa probable |
|---|---|---|
| `ip addr add 10.0.2.15/24 dev eth0» | **el proceso se cuelga**; el log muere en `SYS_RECVMSG» | netlink RTM_NEWADDR sin respuesta del kernel: busybox `ip» espera el ACK y nunca llega |
| `route add default gw 10.0.2.2» | rc=1 | ruta no instalada (ioctl SIOCADDRT no soportado o rechazado) |
| Petición HTTP del host | `curl_rc=56», cuerpo vacío; el servidor no registra ningún GET | el handshake TCP no llega a completarse; hipótesis: ARP/respuesta o checksum en slirp |

## Hallazgo H-13 — el netlink cuelga al llamante

`ip addr add» deja el proceso bloqueado en `recvmsg» sobre el socket netlink. No hay error ni
timeout: el kernel acepta la petición (SYS_SENDMSG) y nunca envía la respuesta. Para un init, esto
es fatal (PID 1 se queda colgado).

Se intentó usar `ifconfig` en vez de netlink. No se comprobó el retorno de la orden.
La IP ya estaba presente, por lo que esa observación no demuestra soporte de escritura.

Consecuencia para el proyecto: cualquier herramienta moderna (`ip», NetworkManager, systemd-networkd)
usa netlink. **Hasta que RTM_NEWADDR responda, la configuración de red estándar de Linux no funciona.**
Es el siguiente bloqueo de red, por delante del TCP.

## Hallazgo H-14 — virtio-net solo en modo moderno

Con el dispositivo por defecto (transicional, BAR de I/O), el kernel registra:

```
virtio: Found device: Invalid
WARN: virtio: I/O BAR is not supported
```

y no aparece interfaz. Con `disable-legacy=on,disable-modern=off» (MMIO moderno) sí se detecta.
El driver no soporta virtio legacy. Afecta a cualquier hipervisor que exponga dispositivos
transicionales por defecto.

## Qué queda para cerrar el hito HTTP

1. Hacer que el kernel responda a RTM_NEWADDR (o documentar la limitación y usar ioctls siempre).
2. Implementar SIOCADDRT o comprobar por qué se rechaza.
3. Depurar el handshake TCP: capturar con `-netdev user» + `filter-dump» de QEMU para ver si el SYN
   llega al invitado y si hay respuesta (ARP incluido).

## Reproducir

```bash
make build          # kernel + ISO base
bash scripts/net-http.sh
```

Salida histórica de aquel intento: `RESULTADO: FAIL» con `HTTP_SERVER_UP» presente y `curl_rc=56».

---

## Actualizacion 2026-12-04: H-13 resuelto (patches/0003)

La hipotesis inicial (el kernel no responde a RTM_NEWADDR) era incompleta. Habia tres piezas:

1. **ACK con pid=0**: la rama SkippedInvalid de try_send no aplicaba el fixup de pid que si recibian los segmentos Parsed. El kernel encolaba el NLMSG_ERROR correctamente (verificado con traza temporal: unicast OK dst_port=7 len=36) pero con nlmsg_pid=0, y busybox lo descartaba y esperaba para siempre.
2. **NEWADDR no parseado**: RtnlSegment::read_from solo aceptaba GETLINK/GETADDR.
3. **Atributos descartados**: AddrAttr::read_from devolvia SkippedUnsupported para todo (solo existia para dumps GETADDR), asi que IFA_LOCAL ni siquiera se leia.

Arreglo (8 ficheros, patches/0003-netlink-newaddr-ack.patch):
- report_error y las respuestas de exito fijan hdr.pid = dst_port siempre.
- read_from acepta NEWLINK y NEWADDR como segmentos Parsed.
- AddrAttr::read_from parsea ADDRESS/LOCAL (v4 y v6), BROADCAST, LABEL y PROTO.
- Nuevo do_new_addr IPv4 en route/kernel/addr.rs (EXCL -> EEXIST; sin direccion -> EINVAL; interfaz inexistente -> ENODEV) y do_new_link minimo en link.rs.
- Nuevo setter set_ipv4_cidr en aster-bigtcp (dyn Iface -> IfaceCommon -> PollableIface -> smoltcp update_ip_addrs).

Validacion (tests/kernel/netlink-newaddr, make repro-netlink):

| Caso | Antes | Despues |
|---|---|---|
| ip addr add 10.0.2.15/24 (EXCL, ya existe) | cuelgue (timeout rc=124) | rc=2 EEXIST inmediato |
| ip addr add 10.0.2.16/24 (nueva) | cuelgue | rc=0 |
| ip addr show eth0 | 10.0.2.15 (hardcodeada) | inet 10.0.2.16/24 brd 10.0.2.255 |
| make repro-procfs | PASS | PASS (sin regresion) |

Limitaciones conocidas y declaradas:
- Una sola CIDR IPv4 por interfaz: NEWADDR reemplaza la anterior (FIXME preexistente de aster-bigtcp sobre el modelo single-CIDR). No hay lista multiple todavia.
- IPv6 en NEWADDR -> EAFNOSUPPORT.
- Cambiar IFF_UP con NEWLINK -> EOPNOTSUPP (los flags de interfaz son inmutables hoy).
- Sin notificacion multicast RTM_NEWADDR a grupos.
- RTM_NEWROUTE sigue sin implementar (la ruta por defecto de smoltcp viene de la creacion de la interfaz, no de netlink).

El handshake TCP del http.server sigue fallando (curl 56): es el siguiente objetivo, separado de H-13.

---

## Actualizacion 2026-12-04 noche: TCP extremo a extremo FUNCIONA (y H-15)

Resultado medido con scripts/net-http.sh (ahora con captura filter-dump a tests/artifacts/net-http.pcap):

| Paso | Resultado |
|---|---|
| curl desde el host (hostfwd 18000) | rc=0, body HTTP_BODY_OK, en el PRIMER intento |
| segundo curl | rc=0, HTTP_BODY_OK |
| captura pcap | ARP en ambos sentidos; SYN -> SYN-ACK -> PSH datos -> FIN graceful en ambos intentos; checksums correctos en ambos sentidos (tcpdump -vvv) |
| control loopback en el invitado | python server en 127.0.0.1:8001 + cliente python: respuesta HTTP correcta, accept4 en traza |
| syscalls distintas en la sesion | 63 |

Es decir: el handshake TCP, la entrega de datos y el cierre graceful funcionan sobre virtio-net + slirp. El fallo anterior (curl 56) NO era de la pila de red.

### H-15 — bind a INADDR_ANY falla con EADDRNOTAVAIL

Quedo al descubierto al sustituir http.server por un servidor propio minimo (socket+listen+accept):
- bind a 127.0.0.1:8001 -> OK, listen + accept4 + datos OK (loopback).
- bind a 0.0.0.0:8000 -> OSError Errno 99 Cannot assign requested address (EADDRNOTAVAIL), el proceso muere antes de listen.
- bind a 10.0.2.15:8000 (IP concreta de eth0) -> OK, y el servicio responde al host.

El test bindea ahora la IP concreta. El arreglo correcto (que el bind wildcard de bigtcp acepte INADDR_ANY eligiendo la direccion de la interfaz) es trabajo de kernel pendiente, registrado en TASKS.

### Por que http.server nunca llego a escuchar

Con http.server el proceso hacia bind + getsockname y dos sockets UDP (consistente con getfqdn/resolucion), pero nunca aparecia SYS_LISTEN en la traza. Sin listen, la pila responde RST a los SYN, que era exactamente el curl 56 observado. El servidor propio si llama a listen y funciona a la primera.

Nota: http.server de CPython usa sockets dual-stack IPv6; el detalle fino de en que llamada se bloquea queda como no verificado, pero el discriminante es claro: con listen() alcanzado, el TCP funciona.

### ARP

La hipotesis del swarm (sin snooping ARP, el primer SYN-ACK se descarta hasta aprender la MAC del gateway) se observa en la captura del intento fallido anterior, pero con el listener real el flujo se recupero y completo sin RST. La mejora de snooping propuesta por el swarm queda como optimizacion registrada, no como bloqueante.

### H-15 resuelto (patches/0004)

El bind wildcard fallaba en tres capas, corregidas en 3 ficheros:
1. route/mod.rs lookup_local_iface: unspecified -> primera interfaz no-loopback con direccion de la familia (fallback loopback). Antes: EADDRNOTAVAIL.
2. aster-bigtcp poll.rs: fallback de busqueda de listener a la clave wildcard (0.0.0.0, puerto) cuando la exacta no casa.
3. aster-bigtcp tcp_listen.rs: si la direccion es unspecified se escucha solo por puerto (smoltcp addr=None) en vez de Some(0.0.0.0), cuyo accepts() exigia dst==0.0.0.0.

Validacion: servidor python minimo bindeando 0.0.0.0:8000 recibe el curl del host (rc=0, HTTP_BODY_OK, primer intento; captura en tests/artifacts/net-http.pcap).
Limitacion: el puerto wildcard se registra solo en la interfaz elegida (no-loopback preferente); una conexion a 127.0.0.1 contra un listener 0.0.0.0 en eth0 no entraria por loopback. Registrar en todas las interfaces queda como TODO en el codigo.

## 16 de diciembre · HTTP con la biblioteca estándar

En la prueba anterior faltaba `listen` después de `bind`. Al preparar
`hosts: files` en `/etc/nsswitch.conf` y una entrada local en `/etc/hosts`, el
módulo original de CPython 3.13.5 llegó a `SYS_LISTEN` en la VM. El mismo
PID atendió dos GET desde dos hilos distintos. El anfitrión confirmó 200
y el cuerpo esperado dos veces y el invitado verificó el cierre del servidor.

[Prueba y configuración](../tests/kernel/net-http-stdlib/README.md) ·
[Extracto real](../tests/evidence/http-stdlib-2026-12-16.txt).

Esta configuración basta para el caso local. No aísla cuál de los cambios
respecto a la imagen anterior fue necesario ni acredita DNS público, TLS,
múltiples interfaces o soporte completo de pthreads.
