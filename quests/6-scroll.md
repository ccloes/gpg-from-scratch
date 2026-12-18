# 📜 Quest 6: The Guildmaster's scroll

> *Two ravens landed at dawn, each carrying a sealed scroll. Both seals read "The Guildmaster." Both signatures check out as "Good." One of them is a lie.*

**You'll learn:** why "Good signature" is only half the story, and how to spot an impostor key that has the exact same name and email as the real one.

> 🚧 **Nothing in `scroll/` yet?** Your instructor hasn't sealed the scroll. Run `git pull`, or ask them. `make verify-scroll` will tell you too.

## 6.1 Get the Guild's keys

```bash
source .env
git pull                                    # the instructor may have just published the scroll
gpg --show-keys scroll/guildmaster-keys.asc
```

Two keys. Same name. Same email. Only the **fingerprints** differ (yours will have different fingerprints than this example):

```
pub   ed25519 2026-12-16 [SC] [expires: 2027-12-16]
      3586AD7F15F3D578D876A6A24924A72F8C7FB101
uid                      The Guildmaster <guildmaster@cipher-guild.example>

pub   ed25519 2026-12-16 [SC] [expires: 2027-12-16]
      FDFD2F884389F297C7921A0D605E8EB0D46AED24
uid                      The Guildmaster <guildmaster@cipher-guild.example>
```

Import both (importing doesn't mean trusting):

```bash
gpg --import scroll/guildmaster-keys.asc
```

## 6.2 Which one is real?

Your instructor will **announce the real fingerprint in class**: out loud, on a slide, or in person. It's also in the [README's finish line](../README.md#-the-finish-line).

> 🧠 Why both? A fingerprint in a git repo is only as trustworthy as the repo. If someone could push a fake key to this repo, they could push a fake fingerprint too. A **second channel** (your instructor's voice) is much harder to fake at the same time.

Compare, then vouch for **only** the real one:

```bash
gpg --lsign-key <THE REAL FINGERPRINT, no spaces>
```

## 6.3 Break the seals

How you open the scrolls depends on how your instructor sealed them (`SEAL_MODE` in `guild.conf`):

<details open><summary><b>🔮 Rune mode</b> (most classes)</summary>

The scrolls are locked with a **passphrase**: your five rune fragments, in order, joined with hyphens. Passphrase encryption uses AES-256, which is already considered quantum-safe.

```bash
make quest                       # shows your runes
gpg --decrypt scroll/scroll-a.asc   # passphrase: rune1-rune2-rune3-rune4-rune5
gpg --decrypt scroll/scroll-b.asc
```

Missing a rune? Finish the quest that awards it.
</details>

<details><summary><b>📮 Roster mode</b></summary>

Your instructor collected everyone's public keys and encrypted the scrolls **to every student's post-quantum key at once**. No passphrase: your private key opens it.

```bash
gpg --decrypt scroll/scroll-a.asc
gpg --decrypt scroll/scroll-b.asc
```

Look at the `encrypted with ky768_cv25519 key, ID ...` lines: one per classmate, all post-quantum. Not your key? Your instructor needs your `out/<name>.pub.asc`.
</details>

## 6.4 Read the bottom lines, not just the top

Both scrolls end in `Good signature from "The Guildmaster"`. Look closer:

```
gpg: Good signature from "The Guildmaster <guildmaster@cipher-guild.example>" [full]
```
versus
```
gpg: Good signature from "The Guildmaster <guildmaster@cipher-guild.example>" [unknown]
gpg: WARNING: This key is not certified with a trusted signature!
gpg:          There is no indication that the signature belongs to the owner.
```

and the `using EDDSA key ...` line tells you exactly which fingerprint signed each one.

**"Good signature" means the math checks out. It does NOT mean the signer is who the name says.** Only your fingerprint check does that.

## 🏁 Check

```bash
make verify-scroll ANSWER=<the word from the REAL scroll>
```

🏅 **Scroll Breaker**, and if you have all six badges: 👑 **You are a full member of the Cipher Guild.**

Fell for the impostor? `make verify-scroll` will tell you, and how to undo it (`gpg --delete-keys <impostor fingerprint>`, then re-import).

## 6.5 Bonus: write back to the Guildmaster ✉️

The Guildmaster left an inbox: open the hosted page at [https://cipher-guild-deaddrop-class-12-17.s3.us-west-2.amazonaws.com/index.html](https://cipher-guild-deaddrop-class-12-17.s3.us-west-2.amazonaws.com/index.html) (or open [`scroll/write-to-the-guildmaster.html`](../scroll/write-to-the-guildmaster.html) locally in your browser) — the field kit page with the **real** Guildmaster key baked in.

The Guildmaster's key carries two encryption subkeys: a post-quantum `ky768_cv25519` one (which `gpg` 2.5 uses) and a classic `cv25519` one, kept **only** so this browser page can work. Your reply from the page is therefore classic encryption. Real organizations keep exactly this kind of "transition" key while their tools catch up.

1. Open it in your browser. Before typing anything, compare the fingerprint it shows with the one your instructor announced. (What if someone had swapped the key inside the page? You'd catch it right here.)
2. Tell the Guildmaster how you spotted the impostor, encrypt, and email or paste it to your instructor.

Only the Guildmaster's private key can read it. Your instructor opens it with `make read FILE=...` in `admin/`.

<details><summary>🤔 Think about it</summary>

* In rune mode the passphrase is literally sitting in `guild.conf`. Did you notice? What does that tell you about "secrets" kept in a public repo?
* In real life, where do people get the "real fingerprint" from? (Business cards, conference slides, a website served over HTTPS, a friend who already verified it, [keys.openpgp.org](https://keys.openpgp.org) email verification...)
* Phishing emails work the same way: the display name is free. What's the email equivalent of checking the fingerprint?
</details>

➡️ Optional: [Quest 7: The S3 Dead Drop](7-deaddrop.md) · [Side quests](side-quests.md)
