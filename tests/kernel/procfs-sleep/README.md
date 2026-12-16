# H-08 · Montar procfs y dormir

`make repro-procfs` monta procfs desde el script de PID 1, espera 3 segundos
y comprueba que el mismo arranque llega al final de la sonda. Se exige
esta secuencia completa, sin duplicados ni pánico posterior.

```text
REPRO_START
REPRO_MOUNT_RC=0
REPRO_SURVIVED
RINUX_PROBE_EXIT=0
```

El 3 de diciembre la base sin el parche 0002 repetía el arranque en vez
de imprimir la marca final. La hipótesis inicial de un fallo del temporizador
quedó descartada. BusyBox iniciaba de nuevo el script porque procfs devolvía
el ejecutable equivocado. [La prueba de H-12](../proc-self-exe/README.md)
inspecciona directamente el intérprete de PID 1. Para el contrato de
estabilidad de 60 segundos de la imagen normal se usa `make stability`.
