#!/usr/bin/env bash
# Builds the single-file encryption page: the template + OpenPGP.js inlined (no CDN, works offline / from file://).
#   web/build.sh                                  → web/encrypt.html (students paste any public key)
#   web/build.sh --key FILE.asc --out PAGE.html   → a page with that public key baked in (read-only)
#   OPENPGP_VERSION=6.3.3 web/build.sh             pin a different OpenPGP.js release from npm
# Needs: npm (only to fetch OpenPGP.js), python3.
set -euo pipefail
# Teaching aid: print main commands (npm, tar, python3) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
npm() { _echo_cmd npm "$@"; command npm "$@"; }
tar() { _echo_cmd tar "$@"; command tar "$@"; }
python3() { _echo_cmd python3 "$@"; command python3 "$@"; }
WEB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="${OPENPGP_VERSION:-6.3.3}"
KEY=""; OUT="$WEB/encrypt.html"; TITLE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --key) KEY="${2:?}"; shift ;;
    --out) OUT="${2:?}"; shift ;;
    --title) TITLE="${2:?}"; shift ;;
    *) echo "usage: build.sh [--key FILE.asc] [--out PAGE.html] [--title TEXT]" >&2; exit 2 ;;
  esac; shift
done

LIB="$WEB/vendor/openpgp-$VERSION.min.js"
if [ ! -f "$LIB" ]; then
  command -v npm >/dev/null || { echo "❌ npm is needed once to download OpenPGP.js $VERSION" >&2; exit 1; }
  tmp="$(mktemp -d)"
  (cd "$tmp" && npm pack --silent "openpgp@$VERSION" >/dev/null && tar xzf "openpgp-$VERSION.tgz")
  mkdir -p "$WEB/vendor"
  # drop the sourcemap comment (the .map file isn't shipped)
  grep -v '^//# sourceMappingURL=' "$tmp/package/dist/openpgp.min.js" >"$LIB"
  cp "$tmp/package/LICENSE" "$WEB/vendor/OPENPGPJS-LICENSE"
  find "$tmp" -type f -delete; find "$tmp" -depth -type d -empty -delete
fi

python3 - "$WEB/src/encrypt.template.html" "$LIB" "$OUT" "$VERSION" "$KEY" "$TITLE" <<'PY'
import json, sys
tpl, lib, out, version, keyfile, title = sys.argv[1:]
html = open(tpl, encoding="utf-8").read()
js = open(lib, encoding="utf-8").read()
if "</script" in js.lower():
    sys.exit("❌ library contains </script, refusing to inline")
preset = '""'
if keyfile:
    k = open(keyfile, encoding="utf-8").read().strip()
    if "PRIVATE KEY" in k:
        sys.exit("❌ that is a PRIVATE key. Refusing to bake it into a web page.")
    if "BEGIN PGP PUBLIC KEY BLOCK" not in k:
        sys.exit("❌ --key must be an armored public key (gpg --armor --export ...)")
    preset = json.dumps(k).replace("</", "<\\/")
html = html.replace("/*__OPENPGP_JS__*/", js).replace('/*__PRESET_KEY__*/""', preset).replace("__OPENPGP_VERSION__", "v" + version)
if title:
    html = html.replace("<h1>🛡️ Encrypt a message</h1>", "<h1>🛡️ " + title.replace("<", "&lt;") + "</h1>")
open(out, "w", encoding="utf-8").write(html)
PY
echo "✅ Built $OUT ($(wc -c <"$OUT" | tr -d ' ') bytes, OpenPGP.js $VERSION inlined${KEY:+, key baked in from $KEY})"
