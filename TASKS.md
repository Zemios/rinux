# TASKS — backlog priorizado

Formato: `[P0|P1|P2] [ÁREA] tarea — criterio de aceptación`. Solo se marcan hechas con evidencia.

## P0 — Desbloquear la Fase 0/1

- [x] `[ENV]` Toolchain kernel: nightly fijado + `rust-src` + QEMU + OVMF instalados.
- [x] `[ENV]` Permisos `/dev/kvm` (grupo kvm) — verificado, QEMU arranca con `-enable-kvm`.
- [x] `[ARCH]` ADR-0001 escrito (estrategia D) — **pendiente de ratificación del usuario**.
- [ ] `[ARCH]` Ratificar la propuesta ADR-0002 con el propietario.
- [x] `[ENV]` `Makefile` raíz con `setup/doctor/build/boot/lint` (audit/image/benchmark pendientes).
- [x] `[BOOT]` Primer arranque verificado en QEMU — 3/3 `make boot` PASS, evidencia en
      `tests/evidence/`.

## P1 — Base reproducible

- [ ] `[CI]` Pipeline: build + tests + arranque headless en cada push.
- [x] `[TEST]` Arranque automático y prueba separada de estabilidad. Ver la [evidencia](tests/evidence/README.md).
- [x] `[DOC]` [Matriz](COMPATIBILITY.md) con 20 números directos y 22 escenarios.
- [ ] `[SEC]` `SECURITY.md`: threat model v0 y política de `unsafe`.
- [ ] `[TOOL]` Auditoría de `unsafe`: script que cuenta bloques y exige `// SAFETY:`.

## P2 — Siguientes

- [x] `[TEST]` Enlazado dinámico glibc validado (true, echo, dash, python3) — `scripts/dynlink.sh`.
- [x] [TEST] Git 2.47.3 en Rinux, salida y código comprobados en `make dynlink`.
- [x] [NET] H-13: netlink RTM_NEWADDR responde (pid correcto + handler IPv4). Ver patches/0003.
- [x] [NET] Configurar una IPv4 existente usando ifconfig, verificar dirección, máscara, permisos y bind tras sustituirla. `make repro-ifconfig` en la suite integrada.
- [ ] [NET] Verificar rutas tras reconfigurar y cambios reales de flags del enlace.
- [ ] [NET] H-14: virtio-net legacy (I/O BAR is not supported).
- [x] [NET] Handshake TCP extremo a extremo: curl -> HTTP_BODY_OK (pcap completo, verificado).
- [x] [NET] H-15: bind a INADDR_ANY: lookup, matching de listener y listen de smoltcp corregidos (patches/0004). Pendiente: registrar en todas las interfaces (loopback incluido).
- [x] [NET] `make net-http-stdlib` valida el http.server de CPython con resolución local, dos GET de curl y parada controlada. [Evidencia](tests/evidence/http-stdlib-2026-12-16.txt).
- [ ] `[TEST]` Ejecutar LTP (subconjunto) contra la base elegida y publicar tasa de éxito.
- [ ] `[BENCH]` Baseline de rendimiento vs Linux en QEMU (mismo hardware virtual).
- [ ] `[USERSPACE]` Init propio + utilidades base.

## Regresiones de arranque y kernel

- [x] H-08 y H-12. PID 1 conserva el intérprete correcto y sobrevive al montar procfs y dormir. `make repro-exe` y `make repro-procfs`.
- [x] Cuatro montajes y 12 latidos de PID 1 sin reinicios en `make stability`.
- [x] Comprobar los dos commits y ocho parches y ejecutar la CI local con `make verify`.
- [x] Acotar la ventana del TSC y comprobar los dos valores de las VM que fallaron. `make test-clock`.
- [ ] Validar el aprovisionamiento completo en un host vacío. El clon nuevo reutilizó dependencias y cachés.
- [x] `rseq` (334): decisión tomada — ENOSYS consciente (ver COMPATIBILITY.md); implementarlo requiere hooks de scheduler.
- [x] Sonda diferencial POSIX de mutex, condición y timeout desde Linux y QEMU.
- [x] Arranque de una consola real por PTY y cierre sin matar PID 1.
- [x] El mismo initramfs obtiene el mismo SHA256 desde directorios y tiempos distintos.
- [x] Persistencia ext2 en dos arranques, con disco de lectura protegido por QEMU.
- [ ] Verificar recuperación tras corte y rendimiento en almacenamiento virtual.
- [ ] Auditoría de syscalls con la lista Pareto de `research/linux-abi.md` (47 cubren programas reales).
