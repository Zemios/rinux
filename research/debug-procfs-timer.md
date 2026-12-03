# Análisis estático: ¿puede montar procfs afectar a timers/wakeup?

Commit analizado: 8c3943b. Análisis de código, sin ejecución. Complementa a
hallazgos-base-asterinas.md (H-08) con evidencia file:line.

## Conclusión corta

No existe ningún punto del código donde montar procfs toque timers, bloqueo o wakeup. El montaje
solo crea el superbloque, un inode raíz y un AnonDeviceId. Los accesos a la tabla de PIDs son
perezosos (lookup, readdir, revalidación). Cualquier explicación que pase por "procfs registra un
timer" es falsa.

## Evidencia del montaje

| Hecho | Evidencia |
|---|---|
| init() de procfs solo registra el tipo de FS | fs/fs_impls/procfs/mod.rs:58-60 |
| ProcFs::new() = device id + superbloque + inode raíz | mod.rs:82-92 |
| ProcFsType::create solo devuelve ProcFs::new() | mod.rs:134-140 |
| Cero referencias a timers en procfs | grep de timer/Timer sin resultados |

## Timers de proceso (descartados como causa directa)

| Hecho | Evidencia |
|---|---|
| Timers por proceso: alarm, virtual, prof | process/process/timer_manager.rs:142-147 |
| Entrega de señal desde work item de alta prioridad | timer_manager.rs:111-132 |
| Solo se arman vía setitimer/alarm | syscall/setitimer.rs:43-46, :91-93 |
| RLIMIT_CPU no se aplica (infinito, sin enforcement) | process/rlimit.rs:50, :83 |

## Camino real del sleep (sin procfs)

nanosleep.rs:85-114 -> Waiter::new_pair() + MonotonicClock::timer_manager() ->
pause_until_or_timeout -> time/wait.rs:184-189 (el callback solo hace waker.wake_up()) ->
cancel_cond devuelve ETIME (time/wait.rs:191-204). Ningún paso menciona procfs.

## Hipótesis que quedan vivas

1. Efecto en el camino de retorno a espacio de usuario tras el montaje (no en procfs): algo que se
   ejecuta después de sys_mount (context switch, liberación de locks, put_path) y que solo se
   activa con un superbloque procfs montado.
2. Ruta de muerte silenciosa: el proceso no recibe una señal visible; podría ser un fallo que mata
   la tarea sin un do_exit normal (por eso no hay pánico ni "terminates with code").
3. ITIMER_PROF/VIRTUAL descartados: si nada los arma, no disparan; solo setitimer los arma.

## Experimentos recomendados

| Experimento | Qué distingue |
|---|---|
| mount proc y morir sin más comandos | si el fallo es el montaje o lo siguiente |
| mount proc en un hijo, el padre sigue | si muere solo el llamante |
| mount proc + sleep 0 vs sleep 30 | si depende del temporizador o del tiempo |
| Repetir 10 veces el mismo caso | mide si es una carrera |
