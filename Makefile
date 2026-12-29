# GPG from Scratch: the Cipher Guild.  Run `make` to see what you can do.
# You type the real gpg commands yourself (that's the point!). `make verify-*` checks your work and awards badges.
SHELL := /bin/bash
.DEFAULT_GOAL := help

-include .env
export STUDENT STUDENT_EMAIL VAULT

.PHONY: help prereqs setup check quest whoami field-kit verify-env \
        verify-forge verify-insure verify-handshake verify-courier verify-notary verify-scroll \
        drop-key drop-keys drop-send drop-inbox clean-local

help: ## Show this help
	@echo ""; echo "  🛡️  GPG from Scratch: the Cipher Guild   (STUDENT=$(or $(STUDENT),<not set>))"; echo ""
	@awk 'BEGIN{FS=":.*## "} /^[a-zA-Z0-9_-]+:.*## /{printf "  \033[36m%-18s\033[0m %s\n",$$1,$$2}' $(MAKEFILE_LIST)
	@echo ""; echo "  Quests are in quests/. Start with quests/1-forge.md"; echo ""

## ---- Setup ------------------------------------------------------------------
prereqs: ## Install GnuPG + a passphrase prompt (WITH_AWS=1 also installs the AWS CLI for Quest 7)
	bash scripts/install-prereqs.sh

setup: ## Create your .env (name, email, vault folder)   FROM=<file> to use one your instructor sent
	bash scripts/setup-env.sh $(if $(FROM),--from $(FROM)) $(if $(FORCE),--force)

check: ## Check gpg is installed and your settings are in place
	bash scripts/check.sh

quest: ## Show your badges and rune fragments
	bash scripts/quest.sh

whoami: ## Print your key's fingerprint (read this to your partner!)
	bash -c 'source scripts/lib.sh; require_student; f=$$(my_fpr); [ -n "$$f" ] || die "No key yet (Quest 1)"; say "$$STUDENT <$$STUDENT_EMAIL>"; say "$$(pretty_fpr $$f)"'

field-kit: ## Open the browser encryption page (web/encrypt.html)
	f="$(CURDIR)/web/encrypt.html"; echo "🧰 file://$$f"; (open "$$f" || xdg-open "$$f" || wslview "$$f") >/dev/null 2>&1 || echo "   (open that address in your browser. In the dev container: right-click web/encrypt.html → Show Preview)"

verify-env: ## Check the tools every quest needs (runs automatically in the dev container)
	@bash scripts/verify-env.sh

## ---- Quest checks (each one awards a badge) -------------------------------------
verify-forge: ## Quest 1: you have your own keypair
	bash scripts/verify.sh forge
verify-insure: ## Quest 2: revocation certificate + secret key backup are in your vault
	bash scripts/verify.sh insure
verify-handshake: ## Quest 3: you exported your key and vouched for a partner's
	bash scripts/verify.sh handshake
verify-courier: ## Quest 4: decrypt + verify your partner's message   FILE=<file they sent you>
	bash scripts/verify.sh courier "$(FILE)"
verify-notary: ## Quest 5: out/oath.txt.sig is your good signature
	bash scripts/verify.sh notary
verify-scroll: ## Quest 6: prove you read the Guildmaster's real scroll   ANSWER=<word>
	bash scripts/verify.sh scroll "$(ANSWER)"

## ---- Quest 7 (optional): the S3 Dead Drop ----------------------------------------
drop-key: ## Publish your public key to the shared bucket's key directory
	bash scripts/deaddrop.sh key
drop-keys: ## Download everyone's public keys to out/s3-keys/ (you still verify before trusting!)
	bash scripts/deaddrop.sh keys
drop-send: ## Leave an ENCRYPTED file for someone   FILE=<file.asc> TO=<their guild name>
	bash scripts/deaddrop.sh send "$(FILE)" "$(TO)"
drop-inbox: ## Download everything left for you to out/inbox/
	bash scripts/deaddrop.sh inbox

clean-local: ## Forget your badges and empty out/ (does NOT touch your keys or vault)
	bash scripts/clean-local.sh
