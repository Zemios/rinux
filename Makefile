# Rinux — punto de entrada único de desarrollo (dentro de WSL2/ext4).
SHELL := /bin/bash
export PATH := $(HOME)/.cargo/bin:$(PATH)
export RINUX_HOME ?= $(CURDIR)
.DEFAULT_GOAL := help
.PHONY: help setup doctor base build boot shell stability test lint audit image clean state ci repro-procfs conformance repro-netlink net-http

help: ## Muestra los targets disponibles
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
setup: ## Instala toolchain, dependencias, base fijada y parches (idempotente)
	@bash scripts/setup.sh
doctor: ## Verifica el entorno
	@bash scripts/doctor.sh
base: ## Muestra el estado de la base vendorizada y sus parches
	@bash scripts/base.sh status
build: ## Compila initramfs + kernel (make image genera la ISO)
	@bash scripts/run.sh build
boot: ## Arranca en QEMU y exige el marcador correcto
	@bash scripts/run.sh boot
shell: ## Arranca Rinux con shell interactiva en la terminal
	@bash scripts/shell.sh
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
ci: ## Verificación completa: build + arranque + estabilidad
	@bash scripts/ci.sh
repro-procfs: ## Reproduce H-08 (procfs + sleep). Debe imprimir PASS
	@bash scripts/repro.sh procfs-sleep
conformance: ## Conformidad diferencial Linux vs Rinux (mismo binario)
	@bash scripts/conformance.sh
repro-netlink: ## Reproduce H-13 (netlink RTM_NEWADDR cuelga)
	@bash scripts/repro.sh netlink-newaddr || true
net-http: ## HTTP extremo a extremo: curl del host contra python en el invitado
	@bash scripts/net-http.sh
state: ## Resumen del estado verificable
	@bash scripts/state.sh
