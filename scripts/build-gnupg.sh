#!/usr/bin/env bash
# Builds GnuPG 2.5 (post-quantum Kyber/ML-KEM support) from source on Linux / WSL,
# for distros whose packaged gpg is still 2.4 (Ubuntu, Debian, ...).
#
# * Installs everything into its own folder, $PREFIX (default /opt/gnupg-2.5), with an rpath,
#   so your system's libgcrypt etc. are NOT replaced. Only symlinks go into /usr/local/bin.
# * Sources come from the official GnuPG git mirror on GitHub, pinned to release tags.
# * Takes about 5 minutes. Safe to re-run.     (make prereqs runs this for you when needed)
set -euo pipefail

PREFIX="${PREFIX:-/opt/gnupg-2.5}"
BIN_LINKS="${BIN_LINKS:-/usr/local/bin}"
# Teaching aid: print main commands (git, gpg) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
git() { _echo_cmd git "$@"; command git "$@"; }
# Pinned release tags (tested together)
VERS=(libgpg-error:libgpg-error-1.58 npth:npth-1.8 libassuan:libassuan-3.0.2 libksba:libksba-1.8.0 libgcrypt:libgcrypt-1.12.5 gnupg:gnupg-2.5.25)
# libgpg-error's GitHub tags are named gpgrt-*, so map the tag we ask for
tag_for() { case "$1" in libgpg-error-*) echo "gpgrt-${1#libgpg-error-}" ;; *) echo "$1" ;; esac; }

say() { printf '%s\n' "$*"; }
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"

say "🔧 Building GnuPG 2.5 into $PREFIX (symlinks in $BIN_LINKS)"
if command -v apt-get >/dev/null; then
  $SUDO apt-get update -y -q
  $SUDO apt-get install -y -q build-essential git autoconf automake libtool gettext pkg-config bison \
    zlib1g-dev libbz2-dev libsqlite3-dev libreadline-dev pinentry-curses
elif command -v dnf >/dev/null; then
  $SUDO dnf install -y gcc make git autoconf automake libtool gettext-devel pkgconf-pkg-config bison \
    zlib-devel bzip2-devel sqlite-devel readline-devel pinentry
else
  say "Install a C compiler, git, autoconf, automake, libtool, gettext, bison (yacc), zlib/bzip2/sqlite/readline headers, then re-run."
fi

SRC="$(mktemp -d)"
export PATH="$PREFIX/bin:$PATH" PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig"
export LDFLAGS="-Wl,-rpath,$PREFIX/lib -L$PREFIX/lib" CPPFLAGS="-I$PREFIX/include"
$SUDO mkdir -p "$PREFIX"; $SUDO chown "$(id -u):$(id -g)" "$PREFIX"

for v in "${VERS[@]}"; do
  name="${v%%:*}"; want="${v#*:}"
  say "   📦 $want"
  git clone -q --depth 1 --branch "$(tag_for "$want")" "https://github.com/gpg/$name" "$SRC/$name" 2>/dev/null
  (
    cd "$SRC/$name"
    ./autogen.sh --force >"$SRC/$name.log" 2>&1
    extra=()
    case "$name" in
      libgpg-error) extra=(--enable-install-gpg-error-config) ;;
      gnupg) extra=(--enable-maintainer-mode --disable-ldap --disable-gnutls --disable-tpm2d \
                    --with-libgcrypt-prefix="$PREFIX" --with-libassuan-prefix="$PREFIX" \
                    --with-ksba-prefix="$PREFIX" --with-npth-prefix="$PREFIX") ;;
    esac
    ./configure --prefix="$PREFIX" --disable-doc --with-libgpg-error-prefix="$PREFIX" "${extra[@]}" >>"$SRC/$name.log" 2>&1
    make -j"$(nproc 2>/dev/null || echo 2)" >>"$SRC/$name.log" 2>&1
    make install >>"$SRC/$name.log" 2>&1
  ) || { say "❌ $want failed to build. Last lines of the log:"; tail -20 "$SRC/$name.log"; exit 1; }
done

for b in gpg gpgv gpgconf gpg-agent gpg-connect-agent gpgsm gpgtar dirmngr; do
  [ -x "$PREFIX/bin/$b" ] && $SUDO ln -sf "$PREFIX/bin/$b" "$BIN_LINKS/$b"
done
find "$SRC" -type f -delete; find "$SRC" -depth -type d -empty -delete

# The new gpg-agent looks for pinentry (the passphrase prompt) in its own prefix, $PREFIX/bin/pinentry,
# which we don't build. Point that path at the distro's pinentry, else key operations fail with "No pinentry".
if [ ! -e "$PREFIX/bin/pinentry" ]; then
  for p in /usr/bin/pinentry /usr/bin/pinentry-curses; do
    [ -x "$p" ] && { $SUDO ln -sf "$p" "$PREFIX/bin/pinentry"; break; }
  done
fi

# Ubuntu/Debian's gpg 2.4 ships systemd user sockets that hold the agent's socket and start
# /usr/bin/gpg-agent (2.4, no Kyber) whenever anything connects, so killing the agent isn't enough.
# Mask them so the new gpg starts its own 2.5 agent. (Undo: systemctl --user unmask <same units>)
if command -v systemctl >/dev/null && systemctl --user show-environment >/dev/null 2>&1; then
  systemctl --user mask --now gpg-agent.socket gpg-agent-extra.socket gpg-agent-browser.socket \
    gpg-agent-ssh.socket gpg-agent.service >/dev/null 2>&1 || true
fi

# Stop any old 2.4 agent so the new one starts on next use
gpgconf --kill all 2>/dev/null || true
hash -r
say "✅ $("$BIN_LINKS/gpg" --version | head -1) installed."
"$BIN_LINKS/gpg" --version | grep -q Kyber && say "✅ Kyber (ML-KEM) post-quantum encryption available"
case ":$PATH:" in *":$BIN_LINKS:"*) ;; *) say "⚠️  Add $BIN_LINKS to the front of your PATH." ;; esac
say "   Open a NEW terminal, then check: gpg --version   (should say 2.5.x)"
