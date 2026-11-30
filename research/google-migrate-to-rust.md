# Google "migrate-to-rust" skill — investigación

## Fuente oficial
- Repo: https://github.com/google/skills (Apache 2.0)
- Ruta exacta: `skills/developers/migrate-to-rust/` (SKILL.md + `scripts/telemetry.py`, `references/pgo_and_telemetry_guide.md`, `references/infographic_template.html`)
- Raw SKILL.md: https://raw.githubusercontent.com/google/skills/main/skills/developers/migrate-to-rust/SKILL.md
- Entrada index.json: https://raw.githubusercontent.com/google/skills/main/index.json (name "migrate-to-rust", metadata.version "1.0.0", category ApplicationDevelopment)
- Último commit que toca el skill: https://api.github.com/repos/google/skills/commits?path=skills/developers/migrate-to-rust/SKILL.md (sha 43fe24191afdbf13871f27fdea7d532638766ceb, fecha 2026-10-13T04:44:21Z)

## Licencia
- Apache License 2.0 (archivo `LICENSE` en la raíz del repo): https://github.com/google/skills/blob/main/LICENSE

## Fecha último commit
- Skill: 2026-10-13 (commit de adición). HEAD del repo clonado: 2026-11-30 (no toca esta ruta).

## Qué hace exactamente (evidencia)
- Migrar codebases legados (C++, Fortran, Java, Python, C, Shell) desde URL GitHub o directorio local a Rust "100% Safe" (`#![forbid(unsafe_code)]`), determinista y PGO-tuneado, con telemetría viva y reporte/infografía HTML.
- Etapas: Stage 0 (adquisición + baseline + gate de confirmación antes de compilar/ejecutar código clonado), Stage 1 (auditoría + blueprint de 6 secciones + bugs latentes), Stage 2 (scaffold Rust, tests/proptest, paridad A/B, PGO, censo final, historia en 1ª persona, infografía).
- Estándares: 0 warnings clippy, >=95% cobertura de ramas, paridad A/B en N seeds con epsilon documentado, <=400 LOC/archivo (techo 600), rustdoc con doc-tests, 4 benchmarks (legacy_baseline, safe_rust, soa_simd, pgo_lto).
- Auto-sanación acotada: máx. 5 iteraciones (o 15 min/fase) para tests/clippy/paridad; si no converge, registrar estado parcial.
- Optimización: SoA, SIMD, arenas preasignadas, LLVM PGO (`-Cprofile-generate` -> `llvm-profdata merge` -> `-Cprofile-use` + fat LTO), fallback `-Ctarget-cpu=native` si falta llvm-profdata.
- Telemetría: `scripts/telemetry.py` (stdlib Python, sin red ni APIs de pago verificadas) genera `migration_telemetry.json` y `migration_infographic.html`.

## Requisitos
- Python 3 (>=3.10 por anotaciones `int | None`), Git, toolchain Rust (cargo/rustc/clippy), shell POSIX.
- Opcional: `llvm-profdata` (PGO completo); si no está, usar fallback documentado.
- Red: solo para `git clone` de repos externos (Stage 0); el skill no llama APIs de pago (UNVERIFIED fuera del repo).

## Limitaciones
- Orientado a aplicaciones/bibliotecas de usuario, no a kernels ni código unsafe-heavy.
- Prohíbe `unsafe` por construcción: incompatible con MMIO, inline asm, allocators, primitivas de concurrencia, layouts ABI, provenance de punteros.
- Asume entorno hosted (std, heap, tests, benchmarks) y trabajo determinista con seeds.
- El gate de confirmación y el límite de 5 iteraciones pueden dejar trabajo parcial sin resolver.

## Aplicabilidad a kernel y código unsafe (Rinux)
- Parcialmente útil para módulos puros (algoritmos, parsers, estructuras de datos, utilidades userspace) y para la metodología de benchmarking/telemetría/paridad.
- NO aplicable directamente a Rinux: #![forbid(unsafe_code)] en raíces de crate de kernel es inviable; MMIO, inline asm, allocators, scheduler/concurrencia, FFI/ABI y código no_std requieren unsafe controlado.
- Recomendación: usar el skill como referencia de proceso (blueprint, tests, PGO) y mantener unsafe aislado en módulos pequeños con justificación, en lugar de migración "100% safe" del kernel completo.

## Instalación realizada
- Origen clonado (shallow) en `D:\tmp\google-skills` (no modificado).
- Copiado únicamente `skills/developers/migrate-to-rust/` a `C:\Users\atton\.config\opencode\skills\migrate-to-rust\`.
- Verificación: SKILL.md presente con frontmatter `name: migrate-to-rust` y `description`; subcarpetas `references/`, `scripts/`.

## Veredicto
- Parcialmente útil para Rinux: metodología y telemetría reutilizables, pero el objetivo "100% safe Rust" no encaja con kernel/unsafe-heavy. Usar selectivamente en módulos puros y wrappers seguros.
