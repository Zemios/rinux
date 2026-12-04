# Red y HTTP sobre Rinux (2026-12-04)

## Lo que funciona

| Paso | Resultado | Evidencia |
|---|---|---|
| Dispositivo virtio-net detectado | **sí** (solo virtio moderno) | `2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> link/ether 52:54:00:12:34:56» |
| Configurar IP con ioctl | **sí** | `inet addr:10.0.2.15 Bcast:10.0.2.255 Mask:255.255.255.0» |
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

Mitigación aplicada en el test: usar `ifconfig» (ioctls SIOCSIFADDR/SIOCSIFNETMASK), que sí
funciona.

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

Salida esperada hoy: `RESULTADO: FAIL» con `HTTP_SERVER_UP» presente y `curl_rc=56».
