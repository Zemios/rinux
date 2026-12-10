# Repro: netlink RTM_NEWADDR cuelga al llamante (H-13)

## Qué hace

Un `/init` mínimo monta procfs/devtmpfs/sysfs, ejecuta `ip addr add 10.0.2.15/24 dev eth0`
con `timeout 5` y después `ip addr show`.

## Esperado (Linux)

```
ip_add_rc=0        (o 2 con 'RTNETLINK answers: File exists' si la IP ya estaba)
ip_show_rc=0
REPRO_SURVIVED
```

## Observado en la base (8c3943b)

- `ip addr add` no retorna: el proceso queda bloqueado en `recvmsg` sobre el socket netlink.
- El log del kernel muere en `SYS_RECVMSG` tras `SYS_SENDMSG`, sin ningún mensaje posterior.
- Con `timeout 5`: `ip_add_rc=124` (matado por timeout) y `REPRO_SURVIVED` (el init sí continúa).

## Controles que funcionaban antes de este repro

| Caso | Resultado |
|---|---|
| `ifconfig eth0 10.0.2.15` (ioctls) | configura la IP |
| `ip link show` (GETLINK dump) | lista eth0 |
| `ip addr show` (GETADDR dump) | lista direcciones |
| `ip addr add` (NEWADDR) | **cuelga** |

## Ejecución

```bash
make repro-netlink
# o directamente:
bash scripts/repro.sh netlink-newaddr
```

Nota: el repro usa `timeout` a propósito, para medir el cuelgue sin perder la salida
del kernel. El criterio de cierre es que `ip_add_rc` sea 0 (o 2/EEXIST) sin timeout,
es decir rc != 124.

## Resultado tras el arreglo (2026-12-04)

| Caso | Antes | Despues |
|---|---|---|
| ip addr add 10.0.2.15/24 (EXCL, duplicada) | cuelgue -> timeout rc=124 | rc=2 (EEXIST) inmediato |
| ip addr add 10.0.2.16/24 (nueva) | cuelgue | rc=0 |
| ip addr show eth0 | 10.0.2.15 | inet 10.0.2.16/24 brd 10.0.2.255 scope global eth0 |

El init de este repro anade primero la duplicada (debe dar EEXIST) y despues la nueva .16.
