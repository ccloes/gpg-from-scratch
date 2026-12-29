#!/usr/bin/env bash
# Checks the instructor's machine has what the admin console needs.   (cd admin && make check)
set -uo pipefail
ok=1
have() { command -v "$1" >/dev/null 2>&1; }
need() { if have "$1"; then echo "✅ $1: $2"; else echo "❌ $1 missing: $3"; ok=0; fi; }
want() { if have "$1"; then echo "✅ $1: $2"; else echo "➖ $1 not found (only needed for: $3)"; fi; }
# Teaching aid: print main commands (gpg, aws) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
gpg() { _echo_cmd gpg "$@"; command gpg "$@"; }
aws() { _echo_cmd aws "$@"; command aws "$@"; }

need gpg "$(gpg --version 2>/dev/null | head -1)" "install GnuPG 2.5+ (from the repo root: make prereqs)"
if have gpg && ! gpg --version | grep -q Kyber; then echo "❌ gpg has no Kyber (post-quantum) support: need GnuPG 2.5+. From the repo root: make prereqs"; ok=0; fi
need git "$(git --version 2>/dev/null)" "install git"
need python3 "$(python3 --version 2>/dev/null)" "needed by make seal to build the reply page (macOS: xcode-select --install; Ubuntu: sudo apt-get install -y python3)"
want aws "$(aws --version 2>&1 | head -1)" "the optional S3 Dead Drop. From the repo root: make prereqs WITH_AWS=1"
want npm "$(npm --version 2>/dev/null)" "upgrading the bundled OpenPGP.js (web/build.sh with a new OPENPGP_VERSION)"
if have aws && [ -n "${DEADDROP_BUCKET:-}${AWS_PROFILE:-}" ]; then
  if id="$(aws sts get-caller-identity --query Arn --output text 2>&1)"; then echo "✅ AWS credentials: $id"; else echo "⚠️  AWS credentials not working: $id"; fi
fi
[ "$ok" = 1 ] && echo "👍 Ready for: make keys seal" || { echo "Fix the ❌ items above."; exit 1; }
