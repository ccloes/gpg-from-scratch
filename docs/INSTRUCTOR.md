# Instructor guide

Everything here runs from `admin/` (`cd admin && make help`). Admin keys live in `admin/.guild-gnupg/`, a separate, git-ignored keyring. Nothing touches your personal `~/.gnupg`.

The lab works with **no cloud resources at all**. The S3 Dead Drop (Quest 7) is an optional add-on.

## Prerequisites (your machine)

| Needed for | What | How |
|---|---|---|
| Everything | **git**, **make**, **GnuPG 2.5+ with Kyber** (post-quantum), **bash** (macOS's built-in 3.2 is fine) | same as students: README *Step 0* (`make prereqs` from the repo root). On Linux this builds 2.5 from source; macOS Homebrew already ships 2.5 |
| `make seal` (builds the reply page) | **python3** | macOS: comes with `xcode-select --install`. Ubuntu/WSL: `sudo apt-get install -y python3`. Fedora: `sudo dnf install -y python3` |
| Optional S3 Dead Drop | **AWS CLI v2** + **your own admin credentials** (profile or SSO) allowed to manage S3 buckets and IAM users/policies/access keys | `make prereqs WITH_AWS=1`, then `aws configure sso` or `aws configure --profile <name>` |
| Optional: upgrading OpenPGP.js | **npm** (Node.js) | only for `OPENPGP_VERSION=x.y.z web/build.sh`; the current version is already bundled |
| Testing the field kit | any modern browser (Chrome, Edge, Firefox, Safari) | |

`cd admin && make check` verifies all of this.

**Or use the dev container** (`.devcontainer/devcontainer.json` → `compose.yaml`, service `lab`, user `student`, `/workspace`). It has everything above except npm, including GnuPG 2.5. The admin keyring (`admin/.guild-gnupg/`) is inside the repo folder, so it stays on your machine (git-ignored). Students can use the same container, and it's the easiest path for WSL users. The first build compiles GnuPG (~5 minutes), so have students build it before class.

## Step A: seal the Guildmaster's scroll (required, ≈5 minutes)

Until you do this, the repo has 🚧 **ADMIN PLACEHOLDER** markers in `README.md`, `guild.conf` and `scroll/README.md`, and Quest 6 tells students the scroll hasn't arrived.

```bash
cd admin
make check            # gpg, git, python3 present? (aws/npm only for the extras)
make setup            # admin/.env: the Guildmaster's name/email, seal mode (optional, defaults are fine)
make keys             # creates the REAL Guildmaster key + an IMPOSTOR key with the identical name/email
                      # → scroll/guildmaster-keys.asc (both public keys, shuffled), prints the real fingerprint
$EDITOR scroll.txt    # your message to the class (keep {{ANSWER}} in it). decoy.txt is the impostor's
make seal             # encrypts + signs both scrolls → scroll/scroll-a.asc, scroll/scroll-b.asc (random which is real)
                      # fills in guild.conf (fingerprints, runes, answer hashes) and the README's finish line
                      # also builds scroll/write-to-the-guildmaster.html (browser page with the real key baked in)
make preview          # decrypts both, so you can see what students will see
cd .. && git add -A scroll guild.conf README.md && git commit -m "Seal the Guildmaster's scroll" && git push
```

**Before class, write down the real fingerprint** (`make fpr`) and put it on a slide or read it aloud at the start of Quest 6. The lesson lands best when students compare the key file against *your voice*, not just the README.

### Two seal modes

| | `MODE=runes` (default) | `MODE=roster` |
|---|---|---|
| How students open it | passphrase = the 5 rune fragments earned in Quests 1–5, joined with `-` | their own private key |
| When you seal | any time before class | **during** class, after collecting keys |
| What it teaches | quest progression; "a secret in a public repo isn't secret" (the runes are in `guild.conf`) | real multi-recipient public-key encryption |

**Roster mode:** have students send you `out/<name>.pub.asc` (or put them in the S3 bucket's `keys/`), drop them in `roster/` at the repo root (or set `ROSTER=`), then `make seal MODE=roster` and push. `make seal` prints every fingerprint it encrypts to: spot-check a few with their owners, which is a nice live demo of the habit you're teaching. Re-run `make seal MODE=roster` for latecomers (it re-encrypts to everyone in `roster/`).

### Changing your mind

* `make seal` again: new runes, new answers, re-randomized a/b. Students must `git pull`.
* `make reset`: back to placeholders (keeps the keys).
* Fixed answers: set `ANSWER=` / `DECOY_ANSWER=` in `admin/.env`.

### Reading replies (Quest 6.5)

Students send you messages encrypted in `scroll/write-to-the-guildmaster.html`. Save one to a file, then `make read FILE=reply.asc`. It's a nice debrief: read a few out (with permission).

### The browser field kit

`web/encrypt.html` is one self-contained file (OpenPGP.js inlined, no network access). Students can double-click it; nothing to host. To publish the Guildmaster reply page (`scroll/write-to-the-guildmaster.html`) on your S3 Dead Drop bucket, run `make deaddrop-web` and validate it with `make deaddrop-test`. Share the **HTTPS** URL (`https://<DEADDROP_BUCKET>.s3.<REGION>.amazonaws.com/index.html`), not the plain-HTTP `s3-website-...` URL — browsers disable Web Crypto (`crypto.subtle`) over HTTP, which breaks OpenPGP.js. You can also bake in any key with `web/build.sh --key <file.asc> --out <page.html>`. Background, and how it differs from the old meerkat page: [`web/README.md`](../web/README.md).

### Protect the Guild keys

Each Guild key (real and impostor) is an Ed25519 primary with **two** encryption subkeys: a classic `cv25519` one, then a post-quantum `ky768_cv25519` one created last, so `gpg` 2.5 always encrypts to the Kyber one. The classic subkey exists only so the browser reply page (OpenPGP.js, no PQC support yet) can encrypt to the Guildmaster. Drop it if you don't use the reply page.

The Guild keys have **no passphrase** so the scripts can run unattended. They exist only in `admin/.guild-gnupg/` (chmod 700, git-ignored). `make backup` writes a passphrase-encrypted tarball you can store elsewhere. If they leak, the worst case is someone forging a scroll. Run `make keys` in a fresh clone (after deleting `admin/.guild-gnupg/`) and re-seal.

## Step B (optional): the S3 Dead Drop (Quest 7)

A single **private** S3 bucket that every student can *read entirely* but write only narrowly. The teaching point is that encryption, not access control, keeps the drops private.

Use your own admin AWS login (profile/SSO). In `admin/.env` set `AWS_PROFILE`, `AWS_DEFAULT_REGION`, `DEADDROP_BUCKET` (globally unique) and `EXPIRES_HOURS`, then:

```bash
cd admin
make deaddrop-bucket                         # bucket + website config (only index.html is public; keys/ & drop/ stay private; 7-day expiry)
make deaddrop-web                            # upload scroll/write-to-the-guildmaster.html → https://<bucket>.s3.<region>.amazonaws.com/index.html
make deaddrop-test                           # verify HTTPS page, 403 on private paths, baked-in key, and encrypt/decrypt round-trip
make deaddrop-policy                         # ONE shared IAM policy, hard-expires after EXPIRES_HOURS
make deaddrop-student STUDENTS="alice bob"   # one IAM user + access key each → admin/out/<name>.env (skips already-created students)
```

Send each student their `admin/out/<name>.env` **privately** (DM, not a shared channel). They append it to their `.env` (Quest 7.1).

| Students can | Students can't |
|---|---|
| list + read every object in the bucket | read any other bucket, or anything outside S3 |
| write `keys/<their-name>.pub.asc` (enforced by `${aws:PrincipalTag/Student}`) | write someone else's `keys/` file |
| write anything under `drop/` | delete objects, change bucket settings |
| | do anything after `EXPIRES_HOURS` (explicit Deny) |

Deliberate trade-off: anyone can write under `drop/<anyone>/`, so a student *could* plant a fake drop "from" someone. Unsigned or unverified drops fail `make verify-courier`. That's a teaching moment, not a bug.

During class: `make deaddrop-audit`. After class: `make deaddrop-teardown` (deletes the users, policy and bucket; asks for `yes`).

> ⚠️ The AWS scripts were written against AWS's documented APIs and IAM policy syntax but **have not been run against a live account**. Do a dry run with a `test` student first: `make deaddrop-student STUDENTS=test`, then in a clone run `make drop-key drop-keys`, send yourself a drop, `make drop-inbox`.

## Running the session (≈2 hours)

| Time | What |
|---|---|
| 0:00 | Story + the two rules (encrypt to their public key, sign with your private key; names are free, fingerprints aren't). Pair students up |
| 0:10 | Step 0–1, Quest 1 (forge). Walk the room for pinentry / `GPG_TTY` issues |
| 0:30 | Quest 2 (insure). Insist on the fire drill |
| 0:45 | Quest 3 (handshake). Make the fingerprint ceremony audible and a bit theatrical |
| 1:00 | Quests 4–5 (courier, notary) |
| 1:30 | **Announce the real Guildmaster fingerprint.** Quest 6 |
| 1:45 | Debrief: who fell for the impostor? Optional Quest 7 / side quests (Git signing is the most useful take-home) |

## Common issues

* **No passphrase prompt / `Inappropriate ioctl for device`:** `export GPG_TTY=$(tty)`. On macOS, `make prereqs` sets up pinentry-mac. In VS Code's terminal on WSL, pinentry-curses works once `GPG_TTY` is set.
* **Students used a different email than `.env`:** `gpg --quick-add-uid <fpr> "Name <right@email>"`, or edit `.env`.
* **GnuPG 2.4 or older (every current Ubuntu, WSL):** no post-quantum support, so `make check` refuses. `make prereqs` builds 2.5 into `/opt/gnupg-2.5` and symlinks it into `/usr/local/bin`. Students must open a new terminal and `gpgconf --kill all`. Budget ~5 minutes of build time, or ask Linux/WSL students to run `make prereqs` before class.
* **Everyone must be on 2.5+:** a 2.4 user can import a classmate's post-quantum key but gets `Unusable public key` when encrypting to it.
* **Why post-quantum, and what isn't:** [`docs/POST-QUANTUM.md`](POST-QUANTUM.md), with references. Good debrief material.
* **A student lost their passphrase:** perfect real-world moment. Import their revocation cert, show `[revoked]`, make a new key.

## Where to send students' welcome message

See [`examples/student-welcome-message.md`](../examples/student-welcome-message.md).
