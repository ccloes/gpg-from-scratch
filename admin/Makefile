# The Guildmaster's console.   cd admin && make help
SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help setup check keys seal preview fpr reset backup page read \
        deaddrop-bucket deaddrop-web deaddrop-test deaddrop-policy deaddrop-student deaddrop-audit deaddrop-teardown

help: ## Show this help
	@echo ""; echo "  🧙 Guildmaster console"; echo ""
	@awk 'BEGIN{FS=":.*## "} /^[a-zA-Z0-9_-]+:.*## /{printf "  \033[36m%-20s\033[0m %s\n",$$1,$$2}' $(MAKEFILE_LIST)
	@echo ""; echo "  Usual order: make setup → make check → make keys → edit scroll.txt → make seal → make preview → git commit + push"; echo ""

## ---- Step A: the Guildmaster's scroll (required) ---------------------------------
setup: ## Create admin/.env from .env.sample (Guildmaster name, seal mode)
	@if [ -f .env ]; then echo "ℹ️  admin/.env exists"; else cp .env.sample .env && chmod 600 .env && echo "📄 Created admin/.env, edit it if you like"; fi

check: ## Check this machine has gpg, git, python3 (and aws/npm for the optional extras)
	@set -a; [ -f .env ] && . ./.env; set +a; bash check.sh

keys: ## Create the real + impostor Guildmaster keys and publish scroll/guildmaster-keys.asc
	@bash guild.sh keys

seal: ## Encrypt + sign the real scroll and the decoy; fill in guild.conf + README   (MODE=runes|roster)
	@bash guild.sh seal

preview: ## Decrypt both sealed scrolls with the admin keyring (proves they work)
	@bash guild.sh preview

fpr: ## Print the REAL Guildmaster fingerprint (announce it in class)
	@bash guild.sh fpr

reset: ## Remove the sealed scrolls and restore the placeholders (keeps the keys)
	@bash guild.sh reset

page: ## Rebuild scroll/write-to-the-guildmaster.html (done by seal)
	@bash guild.sh page

read: ## Decrypt a message a student sent the Guildmaster   FILE=<file>
	@bash guild.sh read "$(FILE)"

backup: ## Passphrase-encrypted backup of the admin keyring (admin/guild-keyring-*.tar.gpg)
	@bash guild.sh backup

## ---- Step B (optional): Quest 7, the S3 Dead Drop --------------------------------
deaddrop-bucket: ## Create the shared S3 bucket + static website hosting (DEADDROP_BUCKET in admin/.env)
	@bash deaddrop-aws.sh bucket

deaddrop-web: ## Upload scroll/write-to-the-guildmaster.html to the S3 website   [FILE=...]
	@bash deaddrop-aws.sh web $(FILE)

deaddrop-test: ## Validate the S3 website + baked-in key + encrypt/decrypt round-trip   [TARGET=...]
	@bash test-web.sh $(TARGET)

deaddrop-policy: ## Create/update the shared student policy (EXPIRES_HOURS=24)
	@bash deaddrop-aws.sh policy

deaddrop-student: ## One IAM user + key per student → admin/out/<name>.env   STUDENTS="alice bob"
	@test -n "$(STUDENTS)" || { echo "Usage: make deaddrop-student STUDENTS=\"alice bob\""; exit 1; }
	@todo=(); \
	for s in $(STUDENTS); do \
	  if [ -f "out/$$s.env" ]; then echo "⏭️  $$s already created (admin/out/$$s.env), skipping"; \
	  else todo+=("$$s"); fi; \
	done; \
	if [ "$${#todo[@]}" -gt 0 ]; then bash deaddrop-aws.sh student "$${todo[@]}"; fi

deaddrop-audit: ## List the bucket's contents and the student users
	@bash deaddrop-aws.sh audit

deaddrop-teardown: ## Delete all student users, the policy and the bucket
	@bash deaddrop-aws.sh teardown
