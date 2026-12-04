# SECURITY — threat model, políticas e invariantes

> v0 (2026-12-04). Estado: **diseñado, no implementado** salvo donde se indique.
> Ámbito actual: Rinux en QEMU con KVM. Nada de esto está validado en hardware físico.

## 1. Alcance y activos

Activos a proteger, en orden de importancia:

1. **Integridad del kernel**: si el kernel ejecuta código arbitrario, no hay seguridad posible.
2. **Aislamiento entre procesos**: memoria, ficheros, señales, credenciales.
3. **Integridad de los datos del usuario** (hoy no hay persistencia; cuando exista, será crítico).
4. **Confidencialidad de secretos** (claves, tokens) cuando exista espacio de usuario real.
5. **Disponibilidad**: el sistema debe degradar, no caerse.

## 2. Adversarios considerados

| Actor | Capacidad | ¿En alcance? |
|---|---|---|
| Proceso local sin privilegios | ejecuta código propio, llama syscalls | **sí** |
| Proceso con CAP_SYS_ADMIN en un namespace | montajes, dispositivos virtuales | sí |
| Dispositivo defectuoso o malicioso | DMA arbitrario, MMIO | sí (mitigación: IOMMU, aún no) |
| Atacante de red | paquetes malformados | sí, cuando haya red validada |
| Cadena de suministro | dependencia o toolchain comprometidos | sí (parcial: pin de commit) |
| Usuario físico con acceso a la máquina | arranque alternativo, DMA físico | **fuera de alcance** v0 |
| Fallo de hardware | errores de memoria o de disco | fuera de alcance (ECC, etc.) |

## 3. Fronteras de confianza

```
[ hardware ] --MMIO/DMA--> [ ostd ] --API segura--> [ kernel ] --syscalls--> [ usuario ]
                              ^ unsafe auditado        ^ Rust seguro            ^ no confiable
```

- **ostd** es la única capa con unsafe. Lo que cruza hacia arriba debe ser una API segura con
  invariantes documentadas.
- **El kernel no confía en el usuario**: cada puntero se valida, cada longitud se comprueba, cada
  syscall puede fallar.
- Un fallo del kernel no debe filtrar datos de otro proceso. Los canales laterales quedan fuera de
  alcance v0 (declarado, no escondido).

## 4. Invariantes de seguridad

| ID | Invariante | Estado |
|---|---|---|
| I1 | Ningún proceso lee o escribe memoria de otro sin un mapeo explícito | PROB (base) |
| I2 | Todo acceso a memoria de usuario se valida antes de usarse (sin TOCTOU) | PROB (base) |
| I3 | Ningún unsafe sin comentario SAFETY con sus invariantes | VAL (scripts/unsafe-audit.sh) |
| I4 | Un proceso sin privilegios no puede montar ni tocar dispositivos | PROB (capabilities) |
| I5 | El kernel no ejecuta memoria de usuario (SMEP) ni la accede sin SMAP | PROB (flags de CPU) |
| I6 | Ninguna página es escribible y ejecutable a la vez (W^X) | PROB |
| I7 | Un fallo de un controlador no puede corromper memoria del kernel | **NI** (drivers en kernel) |
| I8 | Un dispositivo no puede escribir en memoria arbitraria (IOMMU) | **NI** |
| I9 | El arranque verifica la integridad de lo cargado | **NI** |

## 5. Controles actuales (honesto)

| Control | Estado | Nota |
|---|---|---|
| Rust seguro por defecto | IMP | framekernel: unsafe confinado a ostd |
| Inventario de unsafe | VAL | script en CI; ~1515 en ostd, 37 en kernel |
| ASLR | PROB | base; sin medir entropía |
| NX / W^X | PROB | base |
| SMEP / SMAP | PROB | flags presentes; sin prueba de activación |
| Capabilities | PROB | mount exige CAP_SYS_ADMIN |
| seccomp | **NI** | sin filtrado de syscalls |
| LSM (AppArmor/SELinux) | **NI** | sin política obligatoria |
| IOMMU | **NI** | el log muestra "NoIommu" |
| Secure Boot | **NI** | arranque no verificado |
| Auditoría | **NI** | sin registro de seguridad |
| PAM / gestión de usuarios | **NI** | solo root |

## 6. Riesgos principales (ordenados)

1. **R1 — Sin IOMMU**: un dispositivo con DMA puede escribir memoria del kernel. Mitigación futura:
   IOMMU por defecto y drivers en espacio de usuario.
2. **R2 — Drivers en el kernel**: un fallo en un driver compromete todo el sistema.
3. **R3 — unsafe concentrado pero grande**: ~1500 bloques en ostd. Auditable, no auditado.
4. **R4 — Sin sandboxing de aplicaciones**: cualquier binario corre con los privilegios de su uid.
5. **R5 — Cadena de suministro**: pin por commit, pero sin SBOM ni build reproducible bit a bit.
6. **R6 — DoS local**: límites de recursos sin validar (cgroups, RLIMIT_CPU no aplicado).

## 7. Decisiones de diseño relacionadas

- **ADR-0001**: framekernel (unsafe en una capa) como base de la garantía estructural.
- **ADR-0002**: MPL-2.0; política de reutilización (UAPI sí, implementación GPL no).
- **Pendiente ADR**: modelo de aislamiento de drivers con criterios medibles de latencia y
  recuperación.

## 8. Cómo se probará (plan, no implementado)

| Prueba | Herramienta | Fase |
|---|---|---|
| Fuzzing de syscalls | syzkaller (requiere KCOV) | 6 |
| Fallos de memoria controlados | fault injection en el allocator | 4 |
| Presión de recursos | stress + OOM | 4 |
| Concurrencia | Loom en módulos propios | 3 |
| UB en módulos propios | Miri | 3 |
| Regresiones de seguridad | casos del LTP + propios | 3 |

## 9. Política del proyecto

- **No se afirma que Rust haga seguro el sistema.** Rust elimina clases de fallos; no elimina
  errores lógicos, agotamiento de recursos, fallos de hardware ni problemas de diseño.
- **Todo unsafe nuevo** requiere justificación, ámbito mínimo, prueba y revisión antes de integrarse.
- **Toda vulnerabilidad conocida** se registra en PROJECT_STATE.md con su estado; no se oculta.
- **Divulgación**: al no haber usuarios todavía no hay política pública. Se creará antes de la
  primera release utilizable.

## 10. Fuera de alcance v0

- Canales laterales (Spectre/Meltdown y familia): la base debería mitigarlos; no se ha medido.
- Ataques físicos (DMA externo, cold boot).
- Confidencialidad de memoria (sin cifrado de RAM).
- Multi-tenant real (sin namespaces/cgroups validados no se puede afirmar aislamiento).
