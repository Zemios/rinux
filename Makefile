# Rinux — punto de entrada único de desarrollo (dentro de WSL2/ext4).
SHELL := /bin/bash
export PATH := $(HOME)/.cargo/bin:$(PATH)
.DEFAULT_GOAL := help
.PHONY: help setup doctor build boot test lint audit image benchmark clean state

help: ## Muestra los targets disponibles
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
setup: ## Instala/verifica toolchain y dependencias (idempotente)
	@bash scripts/setup.sh
doctor: ## Verifica el entorno
	@bash scripts/doctor.sh
build: ## Compila el kernel
	@bash scripts/run.sh build
boot: ## Arranca en QEMU y exige el marcador correcto
	@bash scripts/run.sh boot
test: ## Batería de tests
	@bash scripts/run.sh test
lint: ## fmt + clippy + unsafe documentado
	@bash scripts/run.sh lint
	@bash scripts/unsafe-audit.sh
clean: ## Limpia artefactos de build
	@bash scripts/run.sh clean
