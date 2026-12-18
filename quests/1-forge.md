# 🔨 Quest 1: Forge your key

> *The Guild's smithy is hot. Every member forges exactly one master key, and nobody, not even the Guildmaster, ever holds it but you.*

**You'll learn:** what a key pair is, why there are really two (or more) keys inside, what a fingerprint is, and how to pick a passphrase and an expiry date.

## 1.1 Look before you forge

```bash
gpg --list-secret-keys     # will output nothing. That's about to change when we add keys...
```

## 1.2 Forge it (post-quantum!) ⚛️

The Guild forges **quantum-resistant** keys. A future quantum computer could break today's classic encryption, and someone could be recording your messages *now* to decrypt them *then*. So your encryption key will use **Kyber (ML-KEM)**, the NIST post-quantum standard, which needs GnuPG 2.5+. (Why, and what's still classic: [docs/POST-QUANTUM.md](../docs/POST-QUANTUM.md).)

You forge it in two strikes of the hammer.

**Strike 1: your identity and signing key** (Ed25519. GnuPG has no post-quantum *signatures* yet):

```bash
gpg --quick-generate-key "Your Name <$STUDENT_EMAIL>" ed25519 cert,sign 2y
```

GnuPG asks for a **passphrase**. This is what protects your private key if someone copies the file off your laptop.

> 🔐 **Passphrase tips.** Long beats clever. Four or five random words (`correct horse battery staple` style) is great. Store it in your password manager. There is no "forgot my passphrase" button, by design.

Copy the 40-character fingerprint it prints (or run `make whoami`).

**Strike 2: your post-quantum encryption subkey:**

replace <YOUR-FINGERPRINT> with the The 40 character fingerprint (a few lines up and a lot of All-caps characters and numbers)
```bash
gpg --quick-add-key <YOUR-FINGERPRINT> ky768_cv25519 encr 2y
```

| Part | Meaning |
|---|---|
| `ed25519` · `cert,sign` | modern elliptic-curve primary key that **C**ertifies and **S**igns |
| `ky768_cv25519` · `encr` | a **hybrid** encryption subkey: ML-KEM-768 (Kyber, post-quantum) **plus** X25519 (classic). An attacker must break both |
| `2y` | expires in 2 years. An expiry is a dead-man's switch: if you lose the key, it stops being trusted on its own. You can extend it any time before it lapses |
| `$STUDENT_EMAIL` | **exactly** the email from your `.env`. The checks look your key up by email |

> 💡 Prefer menus? `gpg --full-generate-key` → `(16) ECC and Kyber` also works, but its defaults are Brainpool curves. The two commands above give you the Guild's standard key.

## 1.3 Inspect your creation

```bash
gpg --list-secret-keys --keyid-format=long $STUDENT_EMAIL
```

You'll see something like:

```
sec   ed25519/E972771C75F24290 2026-12-16 [SC] [expires: 2028-12-15]
      796B57AF644EBF9A774DD0B3E972771C75F24290
uid                 [ultimate] Kyra <kyra@example.com>
ssb   ky768_cv25519/49F76F959F3BADC7 2026-12-16 [E] [expires: 2028-12-15]
      49F76F959F3BADC7F0B0C21ACBFBE0635C7D09B2AD752BCEA71C0A20698661AB
```

| Line | Meaning |
|---|---|
| `sec ... [SC]` | your **primary key**: it **S**igns and **C**ertifies (vouches for other keys and for your own subkeys) |
| the 40-character hex line | your **fingerprint**: uniquely identifies this key. This is your key's real name |
| `uid` | the name and email *attached* to the key. Anyone can type any name; that's why fingerprints matter |
| `ssb ky768_cv25519 [E]` | your **post-quantum encryption subkey**. People encrypt to this one. Its fingerprint is 64 characters because it uses the newer v5 key format |
| `[ultimate]` | you trust this key completely, because it's yours |

Get your fingerprint in a readable form (you'll read it aloud in Quest 3):

```bash
gpg --fingerprint $STUDENT_EMAIL
make whoami
```

## 1.4 Where are the private keys?

```bash
ls ~/.gnupg
ls ~/.gnupg/private-keys-v1.d      # your private keys, encrypted with your passphrase
ls ~/.gnupg/openpgp-revocs.d       # 👀 GnuPG already made you an emergency revocation certificate (Quest 2)
```

Your key lives in `~/.gnupg`, **not** in this repo. Good: git can never accidentally publish it.

## 🏁 Check
run this command to check your work and get your badge!
```bash
make verify-forge
```

🏅 **Keysmith**, plus your first 🔮 **rune fragment**. Write it down!

<details><summary>🤔 Think about it</summary>

* Why does the key have *two* parts (`sec` and `ssb`) instead of one? Why does that make it easy to upgrade to post-quantum signatures later?
* Why is a *hybrid* (Kyber + X25519) safer than Kyber alone, while Kyber is still young?
* If someone steals your laptop, what stands between them and your private key?
* What happens on the expiry date if you do nothing? What if you run `gpg --quick-set-expire <fingerprint> 2y` the week before?
</details>

➡️ [Quest 2: Insure it](2-insure.md)
