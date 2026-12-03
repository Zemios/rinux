# Búsqueda upstream: sleep + procfs mata a init (asterinas @ 8c3943b)

Fecha de búsqueda: 2026-12-03. Solo lectura. Commit base: `8c3943b21` (2026-11-25, "Add LoongArch FPU and SIMD support").

**Veredicto: no se encontró issue ni PR upstream que describa el síntoma, ni fix posterior a 8c3943b que lo corrija.** Hay un commit sospechoso dentro de la base (`4fc1c0107`) que toca exactamente el camino de nanosleep; no está verificado como causa.

## Método
- curl dentro de WSL falló por el quoting de la URL al pasar por PowerShell (`curl: no URL specified`). Las mismas consultas se hicieron con `fetch` desde el runtime; la API de GitHub respondió 200, sin rate limit. No es UNVERIFIED por límites.
- Comprobaciones de ancestría con `/compare/8c3943b...<sha>`.

## 1. Búsqueda de issues y PRs (repo:asterinas/asterinas)

| Consulta | Resultado relevante | Veredicto |
|---|---|---|
| procfs nanosleep | #4220 (PR, cerrado, errores con ubicación) | No relacionado |
| procfs nanosleep is:pr | Mismo #4220 | No relacionado |
| timer wakeup init | #4151 (tracking KVM), #2398 (timer callbacks en todas las CPUs, 2025-09) | Tangencial, sin síntoma |
| "init restart" | #3758 (mover i8042) | Falso positivo, coincidencia en el cuerpo |
| "terminates with code" | 0 resultados | Nada |
| procfs sleep | #3947 (pidfd_getfd, LPE, abierto), #4181 (mountinfo duerme con spin lock, cerrado) | No relacionado con sleep de init |

Ningún issue describe "un proceso que llama a sleep muere al montar procfs" ni "init reinicia en bucle".

## 2. Commits que tocan los paths pedidos (desde 2026-05-01)

**nanosleep.rs**

| SHA | Fecha | Título | En base 8c3943b |
|---|---|---|---|
| 4fc1c0107 | 2026-11-26 | Simplify code in sleep-related syscalls | Sí (ancestro) |
| b1456aaf5 | 2026-07-07 | Fix syscall restart propagation | Sí (ancestro) |
| 289f59fff | 2026-11-13 | Introduce errno! ... | Sí |
| b9cfb5ccf | 2026-08-12 | Restrict visibility of internal aster-core items | Sí |
| 819e7a826 | 2026-07-19 | Refactor the kernel assembler into aster-core | Sí |

**fs_impls/procfs** (commits relevantes; todos en base)

| SHA | Fecha | Título |
|---|---|---|
| 4d9f01fe1 | 2026-11-27 | Introduce BLOCK_SOFTIRQ (solo cambia procfs de rebote) |
| 842575cea | 2026-11-13 | Expose filesystem-specific mount options in /proc |
| b60ce755b | 2026-07-24 | Report mount propagation in proc mountinfo |
| 9229acf1c | 2026-10-30 | Remove SystemTime in aster-core (toca tiempo, posible relación baja) |
| bf5135f01 | 2026-11-03 | /proc/sys/kernel/{overflowuid,overflowgid} |

**process/pid_table.rs**: solo b9cfb5ccf (visibilidad) y 819e7a826 (refactor). Sin cambio de comportamiento.

## 3. Candidato sospechoso dentro de la base

**`4fc1c0107` "Simplify code in sleep-related syscalls"** (2026-11-26, autor Ruihan Li)
- Cambia `kernel/core/src/syscall/nanosleep.rs` (+16/-30), `time/wait.rs`, `pause.rs`, `rt_sigsuspend.rs`, `clock_gettime.rs`.
- Reescribe `do_clock_nanosleep`: ya no calcula `start_time` con `read_clock`. Usa `ManagedTimeout` con `freeze()`, `Clone` y `remain()`. En ERESTARTSYS devuelve el restante con `managed_timeout.remain()`.
- `freeze()` convierte `After(d)` en `When(now+d)`. He leído `wait.rs` en ese commit y la lógica parece correcta por sí sola. No he reproducido nada, así que no hay prueba de que sea la causa.
- Ancestro de 8c3943b (`compare` devuelve `behind`), así que el binario que probáis lo incluye.
- Hipótesis a probar: el camino nanosleep → ERESTARTSYS o la señal de timer cambió; si `sleep` se queda sin timer o recibe una señal inesperada, init puede morir. Procfs podría ser solo un desencadenante de timing.

**`b1456aaf5` "Fix syscall restart propagation"** (2026-07-07): también ancestro. Toca `nanosleep.rs` y muchos syscalls con ERESTARTSYS. Otro candidato a revisar junto con el anterior.

## 4. Fix posterior a 8c3943b

Hay 15 commits en `main` por delante de la base. Ninguno toca procfs, nanosleep, pid_table ni time/wait. El único path de tiempo tocado es `ostd/src/arch/riscv/vm/timer.rs`. Relacionados pero no del síntoma: `885e0f5c4` (lost wakeups en poll, 2026-11-16, ya en base), `73248ff69` (deadlock PTRACE_TRACEME, 2026-11-26, posterior).

**Fix con diff aplicable a 8c3943b: ninguno encontrado.**

## Próximos pasos sugeridos
1. Reproducir con `4fc1c0107` revertido localmente (`git revert 4fc1c0107` sobre 8c3943b) y ver si `sleep 3` deja de morir con procfs montado.
2. Si no cambia nada, revisar `b1456aaf5` del mismo modo.
3. Si hace falta, abrir issue upstream con el repro mínimo (la búsqueda no encontró ninguno igual).

## Limitaciones
- No se ha reproducido el bug ni ejecutado el kernel.
- Búsqueda por texto en GitHub: puede haber issues sin estas palabras clave.
