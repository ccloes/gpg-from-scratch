# 🛡️ GPG from Scratch: the Cipher Guild

**Goal:** by the end of this session you have **your own post-quantum OpenPGP key** (and a backup and an emergency revocation certificate for it), you have **swapped encrypted, signed messages with a classmate**, and you have **opened the Guildmaster's sealed scroll**, without getting fooled by the impostor who sent one too.

You'll use [GnuPG](https://gnupg.org) (`gpg`), the free, open-source implementation of the OpenPGP standard. It's what signs Linux packages, Git commits, and software releases, and it protects journalists' inboxes.

> ⚛️ **Post-quantum from day one.** Every key you make here encrypts with **Kyber / ML-KEM** (NIST FIPS 203), combined with X25519, so messages recorded today stay secret even after quantum computers arrive. That needs **GnuPG 2.5+**. Signatures are still classic Ed25519, because GnuPG has no post-quantum signatures yet. Details and references: [`docs/POST-QUANTUM.md`](docs/POST-QUANTUM.md).

> **The story.** The Cipher Guild is recruiting. To join, you must forge a key, insure it, earn a partner's trust, carry a secret message, notarize an oath, and finally break the Guildmaster's seal. Each quest earns a 🏅 badge and (usually) a 🔮 rune fragment. You'll need all five runes for the final scroll.
>
> Word in the halls is that someone is **impersonating the Guildmaster**. Same name. Same email. Different fingerprint.

| Quest | Badge | You'll learn |
|---|---|---|
| [1. Forge your key](quests/1-forge.md) | 🔨 Keysmith | key pairs, subkeys, **post-quantum (Kyber) encryption keys**, fingerprints, passphrases, expiry |
| [2. Insure it](quests/2-insure.md) | 🛟 Insured | revocation certificates, backups, restore drill |
| [3. The handshake](quests/3-handshake.md) | 🤝 Trusted Hands | exporting/importing keys, **verifying fingerprints**, local signatures |
| [4. Secret courier](quests/4-courier.md) | 📨 Secret Courier | encrypt + sign messages and files, decrypt + verify, the browser field kit |
| [5. The notary](quests/5-notary.md) | 🖋️ Notary | detached and clear signatures, tamper detection, signed Git commits |
| [6. The Guildmaster's scroll](quests/6-scroll.md) | 📜 Scroll Breaker | spotting an impostor key, decrypting the admin's message, writing back to them |
| [7. The S3 Dead Drop](quests/7-deaddrop.md) *(optional)* | | sharing secrets through storage everyone can read (AWS S3) |
| [Side quests](quests/side-quests.md) | | Git signing on GitHub, keyservers, hardware keys, verifying downloads |

```mermaid
flowchart LR
    subgraph you["You"]
        sk["🔐 private key<br/>never leaves your machine<br/>(+ backup in your vault)"]
        pk["🔓 public key<br/>give it to everyone"]
    end
    subgraph partner["Your partner"]
        psk["🔐 their private key"]
        ppk["🔓 their public key"]
    end
    pk -- "they encrypt TO you with it<br/>and verify your signatures" --> partner
    ppk -- "you encrypt TO them with it<br/>and verify their signatures" --> you
    fp{{"🔎 fingerprint check, out loud or in person<br/>the step that stops impostors"}} -.-> pk
    fp -.-> ppk
```

🧰 **No GnuPG handy?** [`web/encrypt.html`](web/encrypt.html) is a one-file web page that encrypts a message to any public key right in your browser and opens a pre-filled email with the result. No server and no install: just open the file. See [`web/README.md`](web/README.md).

**Two rules to remember all day:** *encrypt with their public key, sign with your private key*, and *a name on a key means nothing until you've checked the fingerprint*. More in [`docs/CONCEPTS.md`](docs/CONCEPTS.md); every command is on one page in [`docs/CHEATSHEET.md`](docs/CHEATSHEET.md).

---

## Step 0: Install prerequisites (from a bare machine)

You need **git**, **make**, **GnuPG 2.5 or newer** (for post-quantum keys), and **a web browser** (any modern one, for the field kit page). `make prereqs` installs GnuPG 2.5 and a passphrase prompt (pinentry). Most Linux distros (including Ubuntu in WSL) still package GnuPG 2.4, so there `make prereqs` **builds 2.5 from source** into `/opt/gnupg-2.5` (about 5 minutes, your system's own libraries are left alone). The optional S3 quest also needs the AWS CLI: `make prereqs WITH_AWS=1`, plus keys from your instructor.

<details><summary><b>🍎 macOS</b></summary>

```bash
xcode-select --install              # gives you git + make
# Install Homebrew from https://brew.sh, then:
git clone https://github.com/ccloes/gpg-from-scratch && cd gpg-from-scratch
make prereqs                        # Homebrew gnupg (2.5.x) + pinentry-mac (a proper passphrase dialog)
```
</details>

<details><summary><b>🪟 Windows</b></summary>

Use WSL2 (a real Ubuntu inside Windows). In PowerShell **as Administrator**:
```powershell
wsl --install -d Ubuntu     # reboot when asked, then open "Ubuntu" from the Start menu
```
Then inside Ubuntu:
```bash
sudo apt-get update && sudo apt-get install -y git make
git clone https://github.com/ccloes/gpg-from-scratch && cd gpg-from-scratch
make prereqs
```
`make prereqs` builds GnuPG 2.5 inside Ubuntu (Ubuntu's own package is 2.4, without post-quantum support).
(Prefer native Windows? [Gpg4win](https://gpg4win.org) 5.x includes GnuPG 2.5 and gives you `gpg` in PowerShell, but the `make` helpers here expect bash.)
</details>

<details><summary><b>🐧 Linux (Ubuntu/Debian/Fedora)</b></summary>

```bash
sudo apt-get install -y git make     # or: sudo dnf install -y git make
git clone https://github.com/ccloes/gpg-from-scratch && cd gpg-from-scratch
make prereqs                         # builds GnuPG 2.5 from source if your distro's gpg is older (needs sudo)
```
</details>

`<repo-url>` is the clone URL your instructor gives you. No `git clone` access? On the repo page choose **Code → Download ZIP**.
<details><summary><b>🐳 Any OS: the dev container (nothing to install but Docker)</b></summary>

The repo ships a standard [dev container](https://containers.dev): `.devcontainer/devcontainer.json` → `compose.yaml` (service `lab`) → `.devcontainer/Dockerfile`. It already has GnuPG 2.5 with post-quantum Kyber, git, make, python3 and the AWS CLI, and you work as the non-root user `student` in `/workspace`.

1. Install [Docker Desktop](https://www.docker.com/products/docker-desktop/) (or Docker Engine on Linux) and [VS Code](https://code.visualstudio.com/) with the **Dev Containers** extension.
2. `git clone <repo-url>`, open the folder in VS Code, and choose **Reopen in Container**. The first build takes about 5 minutes, because it compiles GnuPG 2.5.
3. When it finishes, `verify-env.sh` runs on its own and makes a throwaway post-quantum key to prove everything works. Run it again any time.

No VS Code? `docker compose up -d --build && docker compose exec lab bash`. (GitHub Codespaces works too.)

* **Your keys survive rebuilds.** `~/.gnupg` and your vault (`~/gpg-vault`) live in Docker volumes, not in the repo folder. `docker compose down -v` deletes them, so do Quest 2's backup first. For a key you'll keep using after class, consider your real machine.
* **The field kit page:** right-click `web/encrypt.html` → **Show Preview** (Live Preview extension, preinstalled), or open the file from your computer's copy of the repo.
* Skip `make prereqs` and the `GPG_TTY` line below: the container already has them.
</details>

**One more line** so passphrase prompts work in every terminal. Add it to `~/.bashrc` or `~/.zshrc`:
```bash
export GPG_TTY=$(tty)
```

## Step 1: Join the Guild (`.env`)

Run these one at a time:
```bash
make setup        # asks for your guild name (e.g. alice), the email for your key, and your vault folder
make check        # ✅ gpg 2.5.x with post-quantum Kyber, settings OK
gpg --version     # should say 2.5.x. If it still says 2.4, open a NEW terminal
source .env       # puts $STUDENT and $STUDENT_EMAIL in your shell, so you can paste the quest commands as-is
```

Run `source .env` again in every new terminal. Nothing in `.env` is secret (unless you do Quest 7), but it's git-ignored because it's *yours*, not the class's.

> **Use a real email** if you want to keep this key after class (for signing Git commits, say). Use a throwaway like `alice@example.com` if you just want to practice. You can add more emails to a key later.

## Step 2: The quests

Do them in order: each one builds on the last. **You type the real `gpg` commands yourself.** The `make verify-*` commands only *check* your work (they never touch your keys) and award badges.

Find a partner now. Quests 3 and 4 need one.

```bash
make quest        # your badges and runes so far
make help         # every command
```

## 📜 The finish line

<!-- GUILDMASTER-FPR-START -->
**The real Guildmaster's fingerprint** (your instructor will also read it out loud; trust that over this file):

```
C7CA 4F59 3E2A BD61 DE94  1C8F 591D 55CC 76C7 4D6F
```
<!-- GUILDMASTER-FPR-END -->

Quest 6 ends with:
```bash
make verify-scroll ANSWER=<the word from the real scroll>
```
…and 👑 *You are a full member of the Cipher Guild.*

## Step 3: Keep it (or clean up)

Your key lives in `~/.gnupg`, **not** in this repo, so it stays after you delete the folder.

* **Keeping it?** Copy your vault (`~/gpg-vault`) somewhere safe that isn't this laptop, then try the [side quests](quests/side-quests.md) (Git commit signing is the most useful one).
* **Was it just practice?** Delete it: `gpg --delete-secret-and-public-keys $STUDENT_EMAIL`, then delete your vault.
* `make clean-local` forgets your badges and empties `out/`. It never touches keys.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `gpg: signing failed: Inappropriate ioctl for device` / no passphrase prompt | `export GPG_TTY=$(tty)` and try again. On macOS run `make prereqs` (installs pinentry-mac) |
| `gpg: no default secret key` / `No usable secret key for <...>` | The email in `.env` doesn't match your key. `gpg -K` shows your keys. Fix `STUDENT_EMAIL`, or add the email to your key: `gpg --quick-add-uid <old-email> "Name <new-email>"` |
| `There is no assurance this key belongs to the named user` | You haven't verified that key's fingerprint. Do it, then `gpg --lsign-key <their-email>` (Quest 3) |
| `gpg: decryption failed: No secret key` | That message wasn't encrypted to *your* key. Ask the sender to encrypt with `-r <your-email>` after importing your current key |
| `WARNING: This key is not certified with a trusted signature!` | The signature is mathematically fine, but you haven't verified who owns the key. Exactly the point of Quest 6 |
| `make verify-scroll` says the scroll hasn't arrived | The instructor hasn't sealed it yet. Pull the latest: `git pull` |
| `make check`: *too old* / *built without Kyber* | You're on GnuPG 2.4 or older. Run `make prereqs`, open a **new** terminal, check `gpg --version` and `which gpg` (should be `/usr/local/bin/gpg` on Linux, or Homebrew's on macOS). Then `gpgconf --kill all` to restart the agent |
| Your partner gets `Unusable public key` when encrypting to you | They're on GnuPG 2.4, which can't use post-quantum subkeys. They need 2.5+ (`make prereqs`) |
| The browser field kit refuses your key | Expected: OpenPGP.js can't use Kyber keys yet (Quest 4.6) |
| Forgot your passphrase | There's no recovery (that's the point). Revoke the key with your revocation certificate and make a new one |

## FAQ

### How do I delete and regenerate my key?

It depends on why you're starting over:

* **Just want a fresh start (practice / typo / wrong email):**
  1. List your existing key(s) to get the 40-character fingerprint, then delete it (GnuPG will ask you to confirm):
     ```bash
     source .env
     gpg --list-keys "$STUDENT_EMAIL"
     gpg --delete-secret-and-public-keys <40-CHAR-FINGERPRINT>
     ```
     *(If only a public key is left behind, use `gpg --delete-keys <40-CHAR-FINGERPRINT>`. If `gpg --quick-generate-key` still says `A key for "..." already exists`, run `gpg --list-keys` and delete any remaining key with that same name/email.)*
  2. *(Optional)* Remove old backups in `$VAULT` (`rm -rf "$VAULT"`), and run `make clean-local` if you also want to clear `out/` and your badges.
  3. *(Optional)* If you want to change your name or email, run `make setup FORCE=1`.
  4. Repeat [Quest 1](quests/1-forge.md) (`gpg --quick-generate-key` and `gpg --quick-add-key`) and re-run `make verify-forge`.
  5. If you already shared your old key with a partner or uploaded it to the Dead Drop, re-export (`gpg --armor --export "$STUDENT_EMAIL" > "out/$STUDENT.pub.asc"`), re-upload (`make drop-key`), and redo the fingerprint check with your partner.

* **Lost your passphrase or think your key leaked (the real-world way):**
  1. Import your revocation certificate from Quest 2 so the old key is marked `[revoked]`:
     ```bash
     source .env
     gpg --import "$VAULT/revoke-$STUDENT.asc"
     ```
     Send the revoked public key to anyone who had your old key so they stop trusting it.
  2. Forge a new key by repeating [Quest 1](quests/1-forge.md), export it, and redo the Quest 3 fingerprint check with your partner.

## Instructors

See [`docs/INSTRUCTOR.md`](docs/INSTRUCTOR.md). The short version: `cd admin && make setup keys`, edit `admin/scroll.txt`, `make seal`, commit and push. That replaces the 🚧 placeholders. The S3 Dead Drop (Quest 7) is an optional second step.

## Layout

```
.env.sample           template for your personal .env (make setup)
guild.conf            the Guild's PUBLIC settings: Guildmaster fingerprint, runes (filled in by the admin)
Makefile              student commands (make help)
quests/               the quests, one page each
scroll/               the Guildmaster's keys, sealed scrolls and reply page (🚧 placeholder until the admin seals them)
scripts/              setup, checks, badges, S3 dead drop helper
web/                  the field kit: encrypt.html, a single-file browser encryption page (+ its source and build script)
out/                  your scratch folder for exported keys and messages (git-ignored)
admin/                instructor console: Guild keys, sealing the scroll, S3 dead drop setup
docs/                 concepts, post-quantum notes + references, cheat sheet, instructor guide
```

## License

[Apache License 2.0](LICENSE)
