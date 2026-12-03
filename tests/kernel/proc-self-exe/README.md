# Repro: /proc/self/exe devuelve el script en vez del intérprete (H-12)

## Qué hace

Un `/init` que es un script (shebang `#!/bin/sh`) monta procfs y lee `/proc/self/exe`.

## Esperado (Linux)

```
exe=/bin/sh          (o la ruta real de busybox)
EXE_OK
```

## Observado (base 8c3943b, 2026-12-03)

```
exe=/init
EXE_BUG_PRESENTE
```

## Por qué importa

BusyBox despacha sus applets con `execve("/proc/self/exe")`. Si esa ruta apunta al script, cada
applet re-ejecuta `/init` y el arranque entra en un bucle de generaciones (es la causa raíz de
H-08). Cualquier otro programa que se re-ejecute por `/proc/self/exe` falla igual.

## Ejecución

```bash
make repro-procfs      # caso hermano (sleep + procfs)
# o directamente con scripts/repro.sh una vez añadido el caso
```

## Arreglo

Ver H-12 en `research/hallazgos-base-asterinas.md`: usar `ProgramToLoad::elf_path()` al construir
el `ProcessVm`.
