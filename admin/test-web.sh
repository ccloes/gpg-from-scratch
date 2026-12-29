#!/usr/bin/env bash
# Validate the Guildmaster HTML page (local file or live S3 static website):
#   admin/test-web.sh [URL-or-FILE]
# Default: tests the live S3 website from DEADDROP_BUCKET / AWS_DEFAULT_REGION in admin/.env,
#          falling back to scroll/write-to-the-guildmaster.html if DEADDROP_BUCKET is unset.
set -euo pipefail
ADMIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$ADMIN/.." && pwd)"
say() { printf '%s\n' "$*"; }
die() { printf '❌ %s\n' "$*" >&2; exit 1; }
# Teaching aid: print main commands (gpg, curl) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
gpg() { _echo_cmd gpg "$@"; command gpg "$@"; }
curl() { _echo_cmd curl "$@"; command curl "$@"; }
# shellcheck disable=SC1091
[ -f "$ADMIN/.env" ] && { set -a; . "$ADMIN/.env"; set +a; }
# shellcheck disable=SC1091
[ -f "$ROOT/guild.conf" ] && . "$ROOT/guild.conf"

TARGET="${1:-}"
if [ -z "$TARGET" ]; then
  if [ -n "${DEADDROP_BUCKET:-}" ]; then
    REGION="${AWS_DEFAULT_REGION:-us-west-2}"
    TARGET="https://${DEADDROP_BUCKET}.s3.${REGION}.amazonaws.com/index.html"
  else
    TARGET="$ROOT/scroll/write-to-the-guildmaster.html"
  fi
fi

tmp="$(mktemp -d)"
trap 'find "$tmp" -type f -delete; find "$tmp" -depth -type d -empty -delete' EXIT

if [[ "$TARGET" == http://* || "$TARGET" == https://* ]]; then
  say "🌐 Fetching $TARGET ..."
  meta="$(curl -sS -o "$tmp/page.html" -w '%{http_code} %{content_type}' "$TARGET")"
  code="${meta%% *}"
  ctype="${meta#* }"
  [ "$code" = "200" ] || die "Expected HTTP 200, got $code"
  [[ "$ctype" == text/html* ]] || die "Expected text/html Content-Type, got '$ctype'"
  say "✅ HTTP 200 ($ctype, $(wc -c <"$tmp/page.html" | tr -d ' ') bytes)"

  base="${TARGET%/index.html}"
  for p in keys/ drop/test; do
    pcode="$(curl -sS -o /dev/null -w '%{http_code}' "${base%/}/$p")"
    [ "$pcode" = "403" ] || die "Expected HTTP 403 for /$p, got $pcode"
  done
  say "✅ Private paths (/keys/, /drop/) return HTTP 403"
else
  [ -f "$TARGET" ] || die "File not found: $TARGET"
  cp "$TARGET" "$tmp/page.html"
  say "📄 Testing local file $TARGET"
fi

# Extract and validate the inlined OpenPGP.js and baked-in public key
python3 - "$tmp/page.html" "$tmp/baked.pub.asc" <<'PY'
import json, re, sys
html = open(sys.argv[1], encoding="utf-8").read()
if "/*__OPENPGP_JS__*/" in html:
    sys.exit("❌ OpenPGP.js placeholder was not replaced")
if "openpgp" not in html.lower():
    sys.exit("❌ OpenPGP.js not found in HTML")
m = re.search(r'const\s+PRESET_KEY\s*=\s*("(?:\\.|[^"\\])*")\s*;', html)
if not m:
    sys.exit("❌ Could not find PRESET_KEY in HTML")
key = json.loads(m.group(1).replace("<\\/", "</"))
if "PRIVATE KEY" in key:
    sys.exit("❌ PRIVATE KEY found in HTML!")
if "BEGIN PGP PUBLIC KEY BLOCK" not in key:
    sys.exit("❌ PRESET_KEY is not an armored PGP public key")
open(sys.argv[2], "w", encoding="utf-8").write(key + "\n")
PY
say "✅ OpenPGP.js inlined and baked-in public key extracted"

# Check fingerprint matches guild.conf (if present)
baked_fpr="$(gpg --with-colons --show-keys "$tmp/baked.pub.asc" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')"
[ -n "$baked_fpr" ] || die "Could not read fingerprint from baked-in key"
if [ -n "${GUILDMASTER_FPR:-}" ]; then
  [ "$baked_fpr" = "$GUILDMASTER_FPR" ] || die "Baked key fingerprint ($baked_fpr) != GUILDMASTER_FPR ($GUILDMASTER_FPR)"
  say "✅ Baked-in key fingerprint matches GUILDMASTER_FPR ($baked_fpr)"
else
  say "ℹ️  Baked-in key fingerprint: $baked_fpr"
fi

# End-to-end encrypt → decrypt round-trip with the real Guildmaster keyring
mkdir -p "$tmp/gnupg"; chmod 700 "$tmp/gnupg"
gpg --homedir "$tmp/gnupg" --batch --quiet --import "$tmp/baked.pub.asc"
msg="Guildmaster HTML test $(date -u +%Y%m%dT%H%M%SZ)-$RANDOM"
printf '%s\n' "$msg" | gpg --homedir "$tmp/gnupg" --batch --yes --trust-model always \
  --armor --encrypt --recipient "$baked_fpr" --output "$tmp/reply.asc"

decrypted="$(bash "$ADMIN/guild.sh" read "$tmp/reply.asc")"
[ "$decrypted" = "$msg" ] || die "Round-trip mismatch: expected '$msg', got '$decrypted'"
say "✅ End-to-end encrypt → 'make read' decrypt round-trip succeeded!"
