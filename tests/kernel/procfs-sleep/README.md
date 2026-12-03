# Repro: procfs + nanosleep mata al llamante (H-08)

## Qué hace

Un `/init` mínimo monta `procfs` en `/proc`, duerme 3 segundos e imprime `SURVIVED`.

## Resultado esperado (Linux)

```
START
MOUNT_RC=0
SURVIVED
```

## Resultado observado (base fijada 8c3943b, 2026-12-03)

```
START
MOUNT_RC=0
START          <- el proceso murió durante el sleep; el kernel relanzó init
START
...
```

## Controles que aíslan la causa

| Caso | Resultado |
|---|---|
| `sleep` sin montar nada | sobrevive |
| `mount -t tmpfs` + `sleep` | sobrevive |
| `mount -t proc` + bucle de builtins (sin dormir) | sobrevive |
| `mount -t proc` + `sleep` | **muere** |

Por tanto no es el montaje en sí ni el `fork`: es la combinación **procfs montado + proceso
bloqueado en un temporizador**.

## Cómo ejecutarlo

```bash
make repro-procfs
```

Sale con código 0 si imprime `SURVIVED` (bug ausente) y 1 si el proceso muere (bug presente).

## Hipótesis de trabajo (sin confirmar)

La muerte ocurre en el camino de despertar/expirar el temporizador, no en el montaje. Candidatos:
liberación de dentries de procfs por PID (`kernel/core/src/process/pid_table.rs`), o el camino de
`ManagedTimeout` en `nanosleep.rs`. Requiere depuración con símbolos (GDB) sobre el proceso que
muere; no se ha confirmado ninguna.
