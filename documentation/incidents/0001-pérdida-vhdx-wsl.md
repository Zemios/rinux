# INCIDENTE 0001 — Pérdida del disco de la distro WSL Ubuntu

**Fecha:** 2026-11-30
**Severidad:** alta (pérdida de datos del entorno de desarrollo)
**Estado:** contenido — entorno reconstruido; datos antiguos declarados perdidos por decisión del usuario.

## Cronología (verificada)

1. `C:` llegó a **0,01 GB libres**: Docker Desktop retenía 231,9 GB (`docker_data.vhdx`) y la distro
   Ubuntu 41,1 GB. El kernel Asterinas compilado añadió ~13 GB al vhdx.
2. WSL empezó a devolver errores de E/S (`getpwnam(atton) failed`, `I/O error @util.cpp:1358`).
3. Se limpiaron temporales (1,4 GB) y se reinició WSL: recuperado, `C:` a 1,1 GB.
4. `wsl --export Ubuntu D:\WSL\ubuntu-rootfs.tar` **falló dos veces** con `Wsl/Service/E_UNEXPECTED`
   (2,3 min, sin tar). **No existía copia completa del home.**
5. Se copió `ext4.vhdx` (41 GB) a `D:\WSL\Ubuntu\` y se registró con
   `wsl --import-in-place Ubuntu-D`. Verificado: arrancaba, usuario correcto, repo íntegro.
6. `wsl --unregister Ubuntu` (borra el vhdx de C:) y después `wsl --unregister Ubuntu-D`.
   **Efecto no previsto: al desregistrar una distro importada "in place", WSL borra su vhdx.**
   Se eliminó el único ejemplar que quedaba (el de `D:`).
7. `wsl --import-in-place Ubuntu D:\WSL\Ubuntu\ext4.vhdx` → `ERROR_PATH_NOT_FOUND` (el fichero ya no existía).

## Causa raíz (técnica y de proceso)

- **Causa inmediata:** `wsl --unregister` sobre una distro registrada con `--import-in-place`
  elimina el `.vhdx` referenciado. No es una operación que solo toque el registro.
- **Causa de proceso (la importante):** se ejecutó una operación destructiva antes de disponer de
  una copia **verificada** (el export había fallado y no se comprobó ninguna alternativa de backup).
- **Causa de entorno:** `C:` sin margen por Docker; el vhdx creció sin control hasta agotar el disco,
  lo que además provocó el fallo del export.

## Qué se salvó

- Repo Rinux: `git bundle` + `tar.gz` en `D:\WSL-backup\` (creados minutos antes) → **restaurado**.
- Ficheros de Windows intactos.
- El home antiguo (`.ssh`, `.aws`, `.azure`, `code/`, dotfiles, cachés de IDE): **perdido**,
  el usuario decidió no intentar undelete.

## Medidas correctivas (aplicadas)

1. Distro reinstalada **directamente en `D:`** (`wsl --install --location`), no en `C:`.
2. `C:` pasa de 1,1 GB a ~57 GB libres.
3. **Regla nueva (AGENTS.md §2.11):** antes de cualquier `wsl --unregister`, `--move` o operación
   equivalente, comprobar que existe una copia verificada (tamaño + montaje + `git fsck`) y nunca
   ejecutarla en la misma sesión en que se creó la copia.
4. **Backup periódico del repo** a `D:\WSL-backup` (bundle) al final de cada ciclo.
5. El proyecto **no depende de Nix ni de Docker**: initramfs y build se generan con el toolchain
   nativo, lo que reduce la superficie de fallo del entorno.

## Lección para el proyecto

El mismo rigor que exigimos al kernel (nunca marcar algo como hecho sin verificación; diseñar para
fallar de forma controlada) se aplica al entorno: una copia sin verificar no es una copia.
