#!/usr/bin/env bash
# Checks the lab environment: the tools every quest needs, and that gpg is post-quantum capable.
# Runs automatically when the dev container is created (postCreateCommand). Run it any time: verify-env.sh
# Exits non-zero only if something REQUIRED is missing.
set -uo pipefail
ok=1
have() { command -v "$1" >/dev/null 2>&1; }
pass() { printf '  ✅ %s\n' "$*"; }
fail() { printf '  ❌ %s\n' "$*"; ok=0; }
info() { printf '  ➖ %s\n' "$*"; }

echo "🔎 Checking the GPG from Scratch environment"

if have gpg; then
  ver="$(gpg --version | awk 'NR==1{print $3}')"
  case "$ver" in
    2.[5-9]* | 2.[1-9][0-9]* | [3-9]*) pass "gpg $ver ($(command -v gpg))" ;;
    *) fail "gpg $ver is too old: this lab needs GnuPG 2.5+ for post-quantum keys (run: make prereqs)" ;;
  esac
  if gpg --version | grep -q Kyber; then pass "post-quantum Kyber (ML-KEM) supported"; else fail "gpg has no Kyber support (run: make prereqs)"; fi
else
  fail "gpg not found (run: make prereqs)"
fi

for t in git make python3; do
  if have "$t"; then pass "$t: $("$t" --version 2>&1 | head -1)"; else fail "$t not found"; fi
done
if have pinentry-curses || have pinentry || have pinentry-mac; then pass "passphrase prompt (pinentry) installed"; else fail "no pinentry: gpg can't ask for passphrases (run: make prereqs)"; fi
if have aws; then pass "aws: $(aws --version 2>&1 | cut -d' ' -f1) (only for the optional Quest 7)"; else info "aws not installed (only for the optional Quest 7: make prereqs WITH_AWS=1)"; fi

home="${GNUPGHOME:-$HOME/.gnupg}"
mkdir -p "$home" 2>/dev/null && chmod 700 "$home" 2>/dev/null
if [ -w "$home" ]; then pass "keyring folder $home is writable (mode $(stat -c %a "$home" 2>/dev/null || stat -f %Lp "$home"))"; else fail "can't write to $home"; fi

root="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")")/.." && pwd)"
if [ -w "$root" ]; then pass "repo folder $root is writable"; else fail "can't write to $root"; fi
if [ -f "$root/.env" ]; then pass ".env exists"; else info "no .env yet: run make setup (Step 1 of the README)"; fi

# A real end-to-end test in a throwaway keyring: make a PQC key, encrypt, decrypt.
if have gpg && gpg --version | grep -q Kyber; then
  t="$(mktemp -d)"; chmod 700 "$t"
  if gpg --homedir "$t" --batch --passphrase '' --quick-generate-key "env check <check@example.invalid>" ed25519 cert,sign 1d >/dev/null 2>&1 &&
     fpr="$(gpg --homedir "$t" --with-colons -k 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')" &&
     gpg --homedir "$t" --batch --passphrase '' --quick-add-key "$fpr" ky768_cv25519 encr 1d >/dev/null 2>&1 &&
     echo "quantum-safe hello" | gpg --homedir "$t" --batch --trust-model always -e -r "$fpr" 2>/dev/null |
       gpg --homedir "$t" --batch -d 2>/dev/null | grep -q "quantum-safe hello"; then
    pass "end-to-end test: made a Kyber key, encrypted and decrypted a message"
  else
    fail "end-to-end Kyber encrypt/decrypt test failed"
  fi
  gpgconf --homedir "$t" --kill all >/dev/null 2>&1
  find "$t" -mindepth 1 -delete 2>/dev/null; rmdir "$t" 2>/dev/null
fi

if [ "$ok" = 1 ]; then
  echo "👍 Ready. Next: make setup, then quests/1-forge.md"
else
  echo "Fix the ❌ items above."; exit 1
fi
