# siap-server (namti)
SHELL := /bin/bash
.PHONY: help setup update backup status lint check pull-model opencode samba

help: ## Tampilkan target
	@grep -E '^[a-zA-Z_-]+:.*?##' $(MAKEFILE_LIST) | sort | awk 'BEGIN{FS=":.*?## "}{printf "  %-14s %s\n",$$1,$$2}'

setup: ## Bootstrap server (butuh root/sudo)
	sudo ./bootstrap.sh $(ARGS)

update: ## Update sistem + image + restart
	sudo ./scripts/update.sh

backup: ## Backup ke /var/backups
	sudo ./scripts/backup.sh

status: ## Ringkasan kesehatan
	./scripts/status.sh

pull-model: ## Tarik model LLM. make pull-model MODEL=llama3.1
	./scripts/pull-model.sh $(or $(MODEL),llama3.1)

opencode: ## Pasang OpenCode agent
	./scripts/install-opencode.sh

samba: ## Pasang Samba file sharing
	sudo ./scripts/setup-samba.sh

lint: ## shellcheck semua skrip
	shellcheck -x bootstrap.sh nyaa.sh lib/*.sh scripts/*.sh

check: ## Cek sintaks bash
	@bash -n bootstrap.sh nyaa.sh lib/*.sh scripts/*.sh && echo "sintaks OK"
