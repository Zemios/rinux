# ¿Por qué aparece un proceso nuevo ejecutando /init?

Análisis estático sobre 8c3943b. Complementa H-08.

## Lo que el código descarta

| Camino | Evidencia | Veredicto |
|---|---|---|
| El kernel respawnea init | spawn_init_process solo se llama desde init.rs:191 y :240 (arranque) | descartado |
| INIT_PROCESS se puede re-ejecutar | es un Once (init.rs:153-160) | descartado |
| El idle loop relanza init | bsp_idle_loop (init.rs:97-124) solo espera a zombie y entra en pánico | descartado |
| Pánico capturado que vuelve a espacio de usuario | catch_panics_as_oops con PANIC_ON_OOPS=true (thread/oops.rs:25,81) | descartado |
| Reinicio del guest | try_restart en x86 no hace nada (ostd/src/arch/x86/power.rs:70-72); solo hay reset ACPI (kernel/core/src/arch/x86/power.rs:12-20) | improbable (daría PID 1 y banner de arranque) |
| El kernel entra en pánico al morir init | init.rs:116-123 -> abort() -> poweroff (ostd/src/panic.rs:39-44) | no ocurre: no hay banner "Uncaught panic" |

## Consecuencia

Si init muriese de verdad, el kernel entraría en pánico y apagaría la máquina. No ocurre. Pero
tampoco hay ningún camino de kernel que ejecute /init otra vez. La hipótesis con más soporte es que
el nuevo /init lo lanza espacio de usuario: un fork cuyo hijo acaba ejecutando /init de nuevo
(POSIX permite execve("/init") desde cualquier proceso).

## Observación que encaja

En la traza de PIDs, el primer proceso (PID 1) imprime P1 y P2 (montaje OK) y desaparece durante el
sleep. Los siguientes (3, 4, 5...) imprimen P1 y mueren antes de P2, es decir, en el mount. Eso es
coherente con morir al poco de montar procfs, y con que cada nuevo intento vuelva a montar.

## Siguiente paso (GDB)

Breakpoints propuestos (nombres, no direcciones):

- __ostd_panic_handler — debe NO dispararse.
- aster_core::process::posix_thread::exit::do_exit_group — quién sale y con qué estado.
- aster_core::syscall::execve::sys_execve — ver si alguien ejecuta /init otra vez y desde qué proceso.
- ostd::power::restart — descartar reinicio.

No se han podido capturar aún: GDB necesita adjuntarse con el kernel ya cargado y los breakpoints
por software requieren memoria mapeada. Ver PROJECT_STATE.md.
