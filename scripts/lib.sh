#!/usr/bin/env bash
# Shared helpers. Sourced by the other scripts.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Teaching aid: print main commands (gpg, aws) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
gpg() { _echo_cmd gpg "$@"; command gpg "$@"; }
aws() { _echo_cmd aws "$@"; command aws "$@"; }

say()  { printf '%s\n' "$*"; }
die()  { printf '❌ %s\n' "$*" >&2; exit 1; }
warn() { printf '⚠️  %s\n' "$*"; }

# Your settings (name, email, vault) and the Guild's public settings (fingerprints, runes).
# shellcheck disable=SC1091
[ -f "$ROOT/.env" ] && { set -a; . "$ROOT/.env"; set +a; }
# shellcheck disable=SC1091
. "$ROOT/guild.conf"

VAULT="${VAULT:-$HOME/gpg-vault}"
VAULT="${VAULT/#\~/$HOME}"
OUT="$ROOT/out"
GPG_TTY="$(tty 2>/dev/null || true)"; export GPG_TTY

require_student() {
  [[ "${STUDENT:-}" =~ ^[a-z][a-z0-9]{1,15}$ ]] && [ "$STUDENT" != "yourname" ] ||
    die "STUDENT is not set. Run: make setup"
  [[ "${STUDENT_EMAIL:-}" == *@*.* ]] && [ "$STUDENT_EMAIL" != "you@example.com" ] ||
    die "STUDENT_EMAIL is not set. Run: make setup"
}

# Pretty fingerprint: 0E33 3B0D ADEA 1069 1FA9  D567 3711 2F57 1370 954C
pretty_fpr() { echo "$1" | sed -E 's/(.{4})/\1 /g; s/^((.{5}){5})/\1 /; s/ +$//'; }

# Fingerprint of YOUR newest usable secret key for STUDENT_EMAIL (empty if none).
my_fpr() {
  { gpg --with-colons --list-secret-keys "<$STUDENT_EMAIL>" 2>/dev/null || true; } |
    awk -F: '/^sec/{ok=($2!~/[reid]/); next} /^fpr/ && ok {f=$10; ok=0} END{print f}'
}

# Validity of a public key in your keyring: f/u = you vouched for it, - or q = unknown, empty = not imported.
validity_of() {
  { gpg --with-colons --list-keys "$1" 2>/dev/null || true; } | awk -F: '/^pub/{print $2; exit}'
}

# All public keys in the keyring: "<fpr> <validity>"
all_keys() {
  { gpg --with-colons --list-keys 2>/dev/null || true; } |
    awk -F: '/^pub/{v=$2; want=1; next} /^fpr/ && want {print $10, v; want=0}'
}

sha() { if command -v sha256sum >/dev/null; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }
norm_answer() { tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9'; }
