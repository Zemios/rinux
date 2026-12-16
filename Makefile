# Rinux — punto de entrada único de desarrollo (dentro de WSL2/ext4).
SHELL := /bin/bash
export PATH := $(HOME)/.cargo/bin:$(PATH)
export RINUX_HOME ?= $(CURDIR)
.DEFAULT_GOAL := help
.NOTPARALLEL: verify-guest
.PHONY: help setup doctor base build boot shell stability test lint audit image clean state ci repro-procfs conformance repro-netlink net-http conformance-host test-runner verify-host repro-exe dynlink verify-guest test-clock repro-ifconfig verify-base verify net-http-stdlib shell-smoke test-initramfs repro-local-ipv4 repro-connected-route storage-smoke threads threads-host verify-tools verify-full

help: ## Muestra los targets disponibles
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
setup: ## Instala toolchain, dependencias, base fijada y parches (idempotente)
	@bash scripts/setup.sh
doctor: ## Verifica el entorno
	@bash scripts/doctor.sh
verify-base: ## Exige los commits de Asterinas y vDSO y la presencia de los parches
	@bash scripts/base.sh check
base: ## Muestra el estado de la base vendorizada y sus parches
	@bash scripts/base.sh status
build: ## Compila initramfs + kernel (make image genera la ISO)
	@bash scripts/run.sh build
boot: ## Arranca en QEMU y exige el marcador correcto
	@bash scripts/run.sh boot
shell: ## Arranca Rinux con shell interactiva en la terminal
	@bash scripts/shell.sh
shell-smoke: ## Escribe y lee en la shell real de QEMU, y comprueba su salida
	@python3 -B scripts/run_guest.py shell-smoke
storage-smoke: ## Escribe y relee un ext2 efímero tras arrancar otro invitado QEMU
	@python3 -B scripts/run_guest.py storage-smoke
stability: ## Exige PID 1 estable 60 s sin reinicios
	@bash scripts/stability.sh
test: ## Batería de tests
	@bash scripts/run.sh test
lint: ## fmt + clippy + unsafe documentado
	@bash scripts/run.sh lint
	@bash scripts/unsafe-audit.sh
audit: ## Auditoría de unsafe y dependencias
	@bash scripts/unsafe-audit.sh
image: ## Genera la ISO arrancable
	@bash scripts/run.sh image
clean: ## Limpia artefactos de build
	@bash scripts/run.sh clean
verify-tools: ## Comprueba dependencias de la suite completa antes de compilar
	@bash scripts/doctor.sh --verify
verify: ## Desde la base fijada hasta la prueba HTTP, sin ocultar fallos
	@$(MAKE) verify-tools
	@$(MAKE) ci
	@$(MAKE) verify-guest
verify-full: ## Verificación más consola, ext2, hilos y servidor estándar de Python
	@bash scripts/doctor.sh --extended
	@$(MAKE) verify
	@$(MAKE) shell-smoke
	@$(MAKE) storage-smoke
	@$(MAKE) threads
	@$(MAKE) net-http-stdlib
	@echo "PASS: Rinux extended suite"
ci: ## Entorno, base, reloj, build, arranque y estabilidad
	@bash scripts/ci.sh
repro-procfs: ## Reproduce H-08 (procfs + sleep). Debe imprimir PASS
	@bash scripts/repro.sh procfs-sleep
conformance-host: ## Ejecuta la referencia estática Linux sin arrancar Rinux
	@bash scripts/conformance.sh --host-only
test-initramfs: ## Comprueba que el mismo initramfs produce el mismo SHA256
	@bash scripts/test-initramfs.sh
test-clock: ## Prueba el límite de ciclos TSC sobre la base fijada
	@bash scripts/test-clock.sh
test-runner: ## Comprueba que se rechazan resultados falsos o incompletos
	@python3 -B -m unittest discover -s tests/runner -v
threads-host: ## Ejecuta la misma sonda POSIX solo en Linux
	@python3 -B scripts/run_guest.py threads-reference
threads: ## Compara mutex, señal de condición y timeout en Linux y Rinux
	@python3 -B scripts/run_guest.py threads
verify-host: test-runner conformance-host threads-host ## Verifica el comparador y Linux, sin certificar Rinux
	@echo "SKIP: Rinux guest not requested (run make conformance)"
conformance: ## Conformidad diferencial Linux vs Rinux (mismo binario)
	@bash scripts/conformance.sh
repro-exe: ## Verifica el intérprete de /proc/self/exe en un script
	@bash scripts/repro.sh proc-self-exe
repro-ifconfig: ## Prueba ifconfig, máscara, permisos y bind a la nueva IP en QEMU
	@bash scripts/repro.sh ifconfig-addr
repro-local-ipv4: ## Verifica TCP a la propia IPv4 antes y después de cambiarla
	@python3 -B scripts/run_guest.py local-ipv4
repro-connected-route: ## Diagnostica la ruta conectada; no afirma soporte si no hay volcado
	@python3 -B scripts/run_guest.py connected-route
repro-netlink: ## Exige EEXIST sin bloqueo y una dirección nueva visible
	@bash scripts/repro.sh netlink-newaddr
dynlink: ## Comprueba true, echo, dash, Git y Python dinámicos con glibc
	@bash scripts/dynlink.sh
net-http-stdlib: ## Prueba el módulo http.server de CPython con resolución local
	@python3 -B scripts/run_guest.py net-http-stdlib
net-http: ## HTTP extremo a extremo: curl del host contra python en el invitado
	@bash scripts/net-http.sh
verify-guest: test-runner conformance repro-procfs repro-exe dynlink repro-netlink repro-ifconfig repro-local-ipv4 net-http ## Pruebas sobre build/kernel.elf con QEMU
	@echo "PASS: Rinux guest suite"
state: ## Resumen del estado verificable
	@bash scripts/state.sh
