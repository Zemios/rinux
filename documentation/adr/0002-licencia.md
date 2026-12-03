# ADR-0002 — Licencia del proyecto y política de reutilización de código

- **Estado:** propuesto (requiere ratificación explícita del propietario)
- **Fecha:** 2026-12-01
- **Relacionado:** ADR-0001 (base técnica), ADR-0003 (compatibilidad)

## Contexto

El código propio de Rinux necesita licencia antes de recibir contribuciones externas. La elección no
es estética: determina qué podemos enlazar, qué pueden hacer terceros con nuestro código y qué
obligaciones heredamos de la base.

Restricciones reales:

1. La base (**Asterinas**) es **MPL-2.0**: copyleft **por fichero**. Podemos distribuir ficheros
   propietarios junto a los suyos, pero los ficheros derivados de los suyos siguen siendo MPL-2.0.
2. El kernel Linux es **GPL-2.0-only**. Enlazar código suyo en nuestro binario obligaría a liberar
   todo el conjunto bajo GPL-2.0, que además es **incompatible** con GPLv3/Apache-2.0 en la práctica.
   Por eso solo usamos su **UAPI** (números de syscall, structs, constantes), que lleva la
   `Linux-syscall-note`.
3. Queremos permitir producto: un drivers firmado, un componente propietario o un servicio de
   empresa no debería obligar a abrir todo el SO.

## Opciones

| Licencia | Copyleft | Permite ficheros propietarios | Compatible con MPL-2.0 | Patentes | Riesgo |
|---|---|---|---|---|---|
| **MPL-2.0** | por fichero | **sí** | **sí (idéntica)** | concesión explícita | bajo |
| Apache-2.0 | no | sí | sí (MPL-2.0 es compatible al combinarse) | concesión explícita | bajo |
| MIT | no | sí | sí | sin cláusula | alto (sin patentes) |
| GPL-2.0-only | total | no | no | sin cláusula | inaceptable (bloquea producto) |
| GPL-3.0 | total | no | sí | concesión | alto (bloquea drivers firmados) |

## Decisión

**MPL-2.0 para el código propio de Rinux.**

Motivos:

1. **Coherencia con la base.** Un solo modelo mental: lo derivado de Asterinas sigue siendo MPL-2.0 y
   lo nuestro también. No hay fricción al mezclar.
2. **Copyleft por fichero.** Si alguien mejora nuestro kernel, esas mejoras vuelven. Si construye un
   producto encima, puede mantener privados sus ficheros.
3. **Patentes.** Concesión explícita: importante en un SO.
4. **Sin efecto viral sobre el espacio de usuario.** Las aplicaciones que corren sobre Rinux no se
   ven afectadas (no es GPL de binario).

## Política de reutilización (obligatoria)

| Origen | Qué podemos tomar | Qué no |
|---|---|---|
| Asterinas (MPL-2.0) | código, con avisos y ficheros derivados en MPL-2.0 | quitar avisos de copyright |
| Linux kernel (GPL-2.0-only) | **solo UAPI**: números de syscall, layouts, constantes | cualquier `.c`/ `.h` de implementación |
| glibc/musl (LGPL/MIT) | uso como librería dinámica del sistema | copiar su código al nuestro |
| Documentación/man pages | hechos e interfaces | texto literal sin atribución |
| Firmware propietario | distribuirlo como blob separado, si su licencia lo permite | enlazarlo en el kernel |

Regla operativa: **ante la duda, no se copia**. Se reimplementa desde la especificación y se anota la
fuente del dato (por ejemplo, "errno de `EAGAIN` = 11, según `asm-generic/errno.h`").

## Consecuencias

- Todo fichero nuevo propio lleva cabecera `SPDX-License-Identifier: MPL-2.0` (pendiente de aplicar
  de forma masiva cuando exista código propio real).
- El `LICENSE` de la raíz contiene el texto de MPL-2.0.
- Los ficheros vendorizados conservan su licencia original; no se reescriben cabeceras ajenas.
- Si en el futuro se acepta código GPL-2.0-only, este ADR se supera con otro que analice el impacto
  (probablemente obligaría a relicenciar todo el kernel a GPL-2.0).

## Ratificación

Este ADR queda **propuesto** hasta que el propietario del repositorio lo confirme. Cambiarlo implica:
sustituir `LICENSE`, actualizar el README y revisar la tabla anterior. Coste: minutos.
