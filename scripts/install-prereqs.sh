#!/usr/bin/env bash
# Installs GnuPG 2.5+ (post-quantum Kyber support) and a passphrase prompt (pinentry). Optional: AWS CLI for Quest 7.
# Linux distros still package GnuPG 2.4 (no Kyber), so on Linux/WSL this builds 2.5 from source (scripts/build-gnupg.sh).
# macOS (Homebrew), Debian/Ubuntu/WSL (apt), Fedora/RHEL (dnf). Safe to re-run.   DRY_RUN=1 prints only.
set -euo pipefail
DRY_RUN="${DRY_RUN:-0}"; WITH_AWS="${WITH_AWS:-0}"
say() { printf '%s\n' "$*"; }
run() { if [ "$DRY_RUN" = 1 ]; then say "   [dry-run] $*"; else say "   \$ $*"; eval "$@"; fi; }
have() { command -v "$1" >/dev/null 2>&1; }
# Teaching aid: print main commands (gpg) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
gpg() { _echo_cmd gpg "$@"; command gpg "$@"; }
pq_gpg() { have gpg && gpg --version 2>/dev/null | grep -q Kyber; }
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
OS="$(uname -s)"
say "🧰 Installing prerequisites on $OS"

case "$OS" in
  Darwin)
    have brew || { say "Install Homebrew from https://brew.sh first, then re-run 'make prereqs'."; exit 1; }
    if ! pq_gpg; then if have gpg && brew list gnupg >/dev/null 2>&1; then run "brew upgrade gnupg"; else run "brew install gnupg"; fi; fi
    have pinentry-mac || run "brew install pinentry-mac"
    mkdir -p ~/.gnupg && chmod 700 ~/.gnupg
    if ! grep -q '^pinentry-program' ~/.gnupg/gpg-agent.conf 2>/dev/null; then
      run "echo \"pinentry-program \$(brew --prefix)/bin/pinentry-mac\" >> ~/.gnupg/gpg-agent.conf && gpgconf --kill gpg-agent"
    fi
    [ "$WITH_AWS" = 1 ] && { have aws || run "brew install awscli"; }
    ;;
  Linux)
    if have apt-get; then
      run "$SUDO apt-get update -y"
      run "$SUDO apt-get install -y git make pinentry-curses"
      pq_gpg || run "bash '$HERE/build-gnupg.sh'"
      [ "$WITH_AWS" = 1 ] && { have aws || run "$SUDO apt-get install -y unzip curl && tmp=\$(mktemp -d) && curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-\$(uname -m).zip -o \$tmp/a.zip && unzip -q \$tmp/a.zip -d \$tmp && $SUDO \$tmp/aws/install && rm -rf \$tmp"; }
    elif have dnf; then
      run "$SUDO dnf install -y git make pinentry"
      pq_gpg || run "bash '$HERE/build-gnupg.sh'"
      [ "$WITH_AWS" = 1 ] && { have aws || run "$SUDO dnf install -y awscli2"; }
    else say "Unsupported distro. Install GnuPG 2.2+ and pinentry yourself."; exit 1; fi
    ;;
  *) say "Unsupported OS '$OS'. On Windows use WSL2 (see README), or Gpg4win."; exit 1 ;;
esac

[ "$DRY_RUN" = 1 ] && exit 0
hash -r; say ""; gpg --version | head -1
pq_gpg && say "✅ Post-quantum Kyber (ML-KEM) supported" || say "⚠️  This gpg has no Kyber support. Open a new terminal and run: make check"
grep -q 'GPG_TTY' ~/.bashrc ~/.zshrc 2>/dev/null || say "💡 Add this to your ~/.bashrc or ~/.zshrc so passphrase prompts work in every terminal:  export GPG_TTY=\$(tty)"
say "✅ Ready. Next: make setup"
