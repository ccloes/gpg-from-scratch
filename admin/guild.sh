#!/usr/bin/env bash
# The Guildmaster's console. Run through admin/Makefile (cd admin && make help).
#   guild.sh keys      create the real Guildmaster key AND the impostor key (same name!), publish both public keys
#   guild.sh seal      write + encrypt + sign the real scroll and the decoy, fill in guild.conf and the README
#   guild.sh preview   decrypt both scrolls with the admin keyring to prove they work
#   guild.sh fpr       print the real Guildmaster fingerprint (read it aloud / put it on a slide)
#   guild.sh reset     put the placeholders back (deletes the sealed scrolls, keeps the keys)
#   guild.sh backup    passphrase-encrypted tarball of the admin keyring
#   guild.sh page      (re)build scroll/write-to-the-guildmaster.html (browser page with the real key baked in)
#   guild.sh read FILE decrypt a message students sent the Guildmaster
#
# All admin keys live in admin/.guild-gnupg (git-ignored), never in your personal ~/.gnupg.
set -euo pipefail
ADMIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$ADMIN/.." && pwd)"
GH="$ADMIN/.guild-gnupg"
ROLES="$GH/roles"
SCROLLS="$ROOT/scroll"
say() { printf '%s\n' "$*"; }
# Teaching aid: print main commands (gpg, tar) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
gpg() { _echo_cmd gpg "$@"; command gpg "$@"; }
tar() { _echo_cmd tar "$@"; command tar "$@"; }
gpg --version 2>/dev/null | grep -q Kyber || { printf '❌ %s\n' "The admin console needs GnuPG 2.5+ with Kyber (post-quantum). From the repo root: make prereqs" >&2; exit 1; }
die() { printf '❌ %s\n' "$*" >&2; exit 1; }
gpgg() { gpg --homedir "$GH" --batch "$@"; }

# shellcheck disable=SC1091
[ -f "$ADMIN/.env" ] && { set -a; . "$ADMIN/.env"; set +a; }
GUILDMASTER_UID="${GUILDMASTER_UID:-The Guildmaster <guildmaster@cipher-guild.example>}"
MODE="${MODE:-runes}"
ROSTER="${ROSTER:-$ROOT/roster}"

WORDS=(amber anvil aurora badger beacon bramble cinder citadel comet copper dagger dragon ember falcon fennel
  frost galleon garnet glacier griffin harbor hearth hollow indigo iron jasper kestrel lantern lichen lynx marble
  meadow mithril nebula nimbus oak obsidian onyx orchid otter pebble phoenix quartz quill raven ridge rune saffron
  sapphire sparrow spruce tempest thistle thunder topaz tundra vellum willow wyvern yarrow zephyr)
pick() { echo "${WORDS[$((RANDOM % ${#WORDS[@]}))]}"; }
sha() { if command -v sha256sum >/dev/null; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }
norm() { tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9'; }
role() { [ -f "$ROLES" ] && awk -F= -v k="$1" '$1==k{print $2}' "$ROLES"; }
pretty() { echo "$1" | sed -E 's/(.{4})/\1 /g; s/^((.{5}){5})/\1 /; s/ +$//'; }

newkey() { # newkey -> fingerprint of a fresh, passphrase-less Guild key:
  #   Ed25519 primary (signing; GnuPG has no post-quantum signatures yet)
  #   + classic cv25519 subkey (only so the browser reply page, OpenPGP.js, can encrypt to it)
  #   + ky768_cv25519 post-quantum subkey, created LAST so gpg 2.5 always prefers it
  # --yes: the impostor deliberately reuses the exact same name and email
  local f
  f="$(gpgg --yes --passphrase '' --status-fd 1 --quick-gen-key "$GUILDMASTER_UID" default default 1y 2>/dev/null |
    awk '$2=="KEY_CREATED"{print $4}')"
  sleep 1
  gpgg --passphrase '' --quick-add-key "$f" ky768_cv25519 encr 1y 2>/dev/null
  echo "$f"
}

cmd_keys() {
  mkdir -p "$GH"; chmod 700 "$GH"; touch "$ROLES"
  if [ -z "$(role real)" ]; then
    f="$(newkey)"; echo "real=$f" >>"$ROLES"; say "🔑 Created the REAL Guildmaster key: $(pretty "$f")"
  fi
  if [ -z "$(role impostor)" ]; then
    f="$(newkey)"; echo "impostor=$f" >>"$ROLES"; say "🎭 Created the IMPOSTOR key (same name and email!): $(pretty "$f")"
  fi
  # Publish both public keys in one file, in random order, so students must use the fingerprint to tell them apart.
  if [ $((RANDOM % 2)) = 0 ]; then a="$(role real)"; b="$(role impostor)"; else a="$(role impostor)"; b="$(role real)"; fi
  gpgg --armor --export "$a" "$b" >"$SCROLLS/guildmaster-keys.asc"
  say "📤 Wrote scroll/guildmaster-keys.asc (both public keys, shuffled)"
  say ""
  say "   REAL Guildmaster fingerprint (announce this out loud in class / put it on your slide):"
  say "   $(pretty "$(role real)")"
  say ""
  say "➡️  Next: edit admin/scroll.txt (your message) and run: make seal"
}

write_conf() { # write_conf SEALED MODE RUNES ANSWER_HASH DECOY_HASH
  cat >"$ROOT/guild.conf" <<EOF
# The Cipher Guild: PUBLIC settings shared by everyone in the class.
# Nothing in here is secret. Written by the admin's \`make seal\` on $(date +%Y-%m-%d).
# (Yes, the runes are right here. A secret in a public repo is no secret: that's a lesson too.
#  For a scroll that only your classmates can open, the admin uses MODE=roster.)
$( [ -z "$1" ] && printf '\n# 🚧 ADMIN PLACEHOLDER 🚧  Not sealed yet. Admin: cd admin && make keys seal\n' )

GUILD_SEALED="$1"
SEAL_MODE="$2"
GUILDMASTER_FPR="$(role real)"
IMPOSTOR_FPR="$(role impostor)"
RUNES="$3"
SCROLL_ANSWER_SHA256="$4"
DECOY_ANSWER_SHA256="$5"
EOF
}

update_readme() { # replace the block between the markers in README.md
  local block="$1" f="$ROOT/README.md"
  # Pass via the environment: BSD awk (macOS) rejects newlines in `-v` values.
  BLOCK="$block" awk '
    /<!-- GUILDMASTER-FPR-START -->/ {print; print ENVIRON["BLOCK"]; skip=1; next}
    /<!-- GUILDMASTER-FPR-END -->/ {skip=0}
    !skip {print}' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
}

cmd_seal() {
  [ -n "$(role real)" ] || die "No Guild keys yet. Run: make keys"
  [ -f "$ADMIN/scroll.txt" ] && [ -f "$ADMIN/decoy.txt" ] || die "admin/scroll.txt and admin/decoy.txt are required"
  answer="${ANSWER:-$(pick)$(pick)}"; decoy="${DECOY_ANSWER:-$(pick)$(pick)}"
  [ "$(printf '%s' "$answer" | norm)" != "$(printf '%s' "$decoy" | norm)" ] || decoy="${decoy}x"
  tmp="$(mktemp -d)"; trap 'find "$tmp" -type f -delete; rmdir "$tmp"' EXIT
  # Lines starting with # are notes for you and are left out of the scroll.
  grep -v '^#' "$ADMIN/scroll.txt" | sed "s/{{ANSWER}}/$answer/g; s/{{GUILDMASTER_FPR}}/$(pretty "$(role real)")/g" >"$tmp/real.txt"
  grep -v '^#' "$ADMIN/decoy.txt" | sed "s/{{DECOY_ANSWER}}/$decoy/g" >"$tmp/decoy.txt"

  # Random letters, so the file name doesn't give away which one is real
  if [ $((RANDOM % 2)) = 0 ]; then rf=scroll-a.asc; df=scroll-b.asc; else rf=scroll-b.asc; df=scroll-a.asc; fi

  case "$MODE" in
    runes)
      runes="$(pick) $(pick) $(pick) $(pick) $(pick)"
      pass="$(echo "$runes" | tr ' ' '-')"
      for x in "real:$(role real):$rf" "decoy:$(role impostor):$df"; do
        IFS=: read -r src key dst <<<"$x"
        gpgg --yes --pinentry-mode loopback --passphrase "$pass" --armor --symmetric --sign \
          --local-user "$key" --output "$SCROLLS/$dst" "$tmp/$src.txt"
      done
      say "🔮 Runes (students earn one per quest): $runes   →  passphrase: $pass"
      ;;
    roster)
      runes=""
      shopt -s nullglob; files=("$ROSTER"/*.asc); shopt -u nullglob
      [ "${#files[@]}" -gt 0 ] || die "No public keys in $ROSTER/. Collect students' out/<name>.pub.asc there first."
      gpgg --import "${files[@]}" 2>/dev/null
      recips=()
      say "📜 Encrypting to these keys. CHECK each fingerprint with its owner (or at least eyeball the list):"
      for f in "${files[@]}"; do
        fp="$(gpg --with-colons --show-keys "$f" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')"
        uid="$(gpg --with-colons --show-keys "$f" 2>/dev/null | awk -F: '/^uid/{print $10; exit}')"
        [ -n "$fp" ] || { say "   ⚠️  skipping $f (not a public key)"; continue; }
        if gpg --with-colons --show-keys "$f" 2>/dev/null | awk -F: '/^sub/ && $4==8 {k=1} END{exit !k}'; then
          say "   $(pretty "$fp")  $uid"
        else
          say "   $(pretty "$fp")  $uid   ⚠️  no post-quantum (Kyber) subkey: this student's copy is classic-only"
        fi
        recips+=(--recipient "$fp")
      done
      for x in "real:$(role real):$rf" "decoy:$(role impostor):$df"; do
        IFS=: read -r src key dst <<<"$x"
        gpgg --yes --trust-model always --armor --sign --encrypt --local-user "$key" --encrypt-to "$(role real)" \
          "${recips[@]}" --output "$SCROLLS/$dst" "$tmp/$src.txt"
      done
      ;;
    *) die "MODE must be runes or roster" ;;
  esac

  write_conf yes "$MODE" "$runes" "$(printf '%s' "$answer" | norm | sha)" "$(printf '%s' "$decoy" | norm | sha)"
  update_readme "$(printf '%s\n\n%s\n%s\n%s' \
    "**The real Guildmaster's fingerprint** (your instructor will also read it out loud; trust that over this file):" \
    '```' "$(pretty "$(role real)")" '```')"
  cat >"$SCROLLS/README.md" <<EOF
# 📜 The Guildmaster's scrolls

Two sealed scrolls arrived. Both claim to be from **The Guildmaster**. Only one of them is.

| File | What it is |
|---|---|
| \`guildmaster-keys.asc\` | two public keys, both named "$(echo "$GUILDMASTER_UID" | sed 's/</\&lt;/; s/>/\&gt;/')" |
| \`scroll-a.asc\` | a sealed scroll |
| \`scroll-b.asc\` | another sealed scroll |

Sealed on $(date +%Y-%m-%d) in **$MODE** mode. Instructions: [Quest 6](../quests/6-scroll.md).
EOF
  cmd_page
  say "✅ Sealed. Real scroll: scroll/$rf (answer: $answer)   Decoy: scroll/$df (answer: $decoy)"
  say "➡️  Check it: make preview     Then commit + push: git add -A ../scroll ../guild.conf ../README.md && git commit -m 'Seal the scroll'"
}

cmd_page() {
  [ -n "$(role real)" ] || die "No Guild keys yet. Run: make keys"
  gpgg --armor --export "$(role real)" >"$GH/real.pub.asc"
  bash "$ROOT/web/build.sh" --key "$GH/real.pub.asc" --out "$SCROLLS/write-to-the-guildmaster.html" --title "Write to the Guildmaster"
}

cmd_read() {
  [ -n "${1:-}" ] && [ -f "$1" ] || die "Usage: make read FILE=<message a student sent>"
  gpgg --decrypt "$1"
}

cmd_preview() {
  # shellcheck disable=SC1091
  . "$ROOT/guild.conf"
  [ "$GUILD_SEALED" = yes ] || die "Nothing sealed yet."
  for s in "$SCROLLS"/scroll-*.asc; do
    say "━━━━━━━━ $(basename "$s") ━━━━━━━━"
    if [ "$SEAL_MODE" = runes ]; then
      gpgg --pinentry-mode loopback --passphrase "$(echo "$RUNES" | tr ' ' '-')" --decrypt "$s"
    else
      gpgg --decrypt "$s"
    fi
  done
}

cmd_reset() {
  find "$SCROLLS" -maxdepth 1 \( -name 'scroll-*.asc' -o -name 'write-to-the-guildmaster.html' \) -delete
  cat >"$SCROLLS/README.md" <<'EOF'
# 📜 The Guildmaster's scrolls

> 🚧 **ADMIN PLACEHOLDER** 🚧
> The Guildmaster hasn't sealed the scrolls yet. When they do, this folder will hold:
>
> * `guildmaster-keys.asc`: public keys claiming to be the Guildmaster
> * `scroll-a.asc` and `scroll-b.asc`: two sealed scrolls. Only one is genuine.
> * `write-to-the-guildmaster.html`: a browser page for sending the Guildmaster an encrypted reply
>
> Admins: see [docs/INSTRUCTOR.md](../docs/INSTRUCTOR.md) (`cd admin && make keys seal`).
EOF
  write_conf "" "" "" "" ""
  update_readme "$(printf '%s' '> 🚧 **ADMIN PLACEHOLDER** 🚧 The Guildmaster has not published a fingerprint yet. Your instructor will announce it in class.')"
  say "🧽 Placeholders restored (Guild keys kept in admin/.guild-gnupg)."
}

cmd_backup() {
  [ -d "$GH" ] || die "No admin keyring to back up."
  out="$ADMIN/guild-keyring-$(date +%Y%m%d).tar.gpg"
  tar -C "$ADMIN" -cf - .guild-gnupg | gpg --symmetric --output "$out"
  say "💾 $out (passphrase-encrypted). Store it off this machine; it's git-ignored."
}

case "${1:-}" in
  keys) cmd_keys ;;
  seal) cmd_seal ;;
  preview) cmd_preview ;;
  fpr) [ -n "$(role real)" ] || die "No keys yet"; pretty "$(role real)" ;;
  reset) cmd_reset ;;
  backup) cmd_backup ;;
  page) cmd_page ;;
  read) cmd_read "${2:-}" ;;
  *) die "usage: guild.sh keys|seal|preview|fpr|reset|backup|page|read FILE" ;;
esac
