# 🛟 Quest 2: Insure it

> *A Guild member who loses their key is a ghost: nobody can write to them, and anyone who finds it can sign in their name. The Guild's insurers want two things from you before you go any further.*

**You'll learn:** the two documents every key owner should have *before* they need them: a **revocation certificate** and a **backup**. Most people skip this. Most people regret it.

## 2.1 Make your vault

Your vault is a folder **outside this repo** (git must never see what goes in it). The default is `~/gpg-vault`.

```bash
source .env
mkdir -m 700 -p $VAULT      # 700 = only you can read it
```

## 2.2 The revocation certificate ("the emergency brake")

A revocation certificate is a small, pre-signed statement that says *"this key is dead, don't use it."* If your key is stolen, or you forget the passphrase, you publish this and everyone's GnuPG stops trusting the key. You must make it **while you still have the key**, which is why you do it now.

```bash
gpg --output $VAULT/revoke-$STUDENT.asc --generate-revocation $STUDENT_EMAIL
```

Answer: `y`, reason `1 = Key has been compromised` (if you ever use it, that's usually why), an empty description, `y`, then your passphrase.

```bash
cat $VAULT/revoke-$STUDENT.asc
```

> ⚠️ Anyone who has this file can kill your key, but they can't impersonate you with it. Keep it private, but it's less dangerous than the backup below.
> (GnuPG also auto-made one in `~/.gnupg/openpgp-revocs.d/`. Now you have one in a place you control.)

## 2.3 The backup

```bash
gpg --armor --export-secret-keys --output $VAULT/secret-$STUDENT.asc $STUDENT_EMAIL
# NEVER PRINT YOUR PRIVATE KEY IN THE REAL WORLD, however, for this learning session, run the command below to see what your private key is
cat $VAULT/secret-$STUDENT.asc
```

This is your private key, **still locked with your passphrase**. `--armor` makes it printable text instead of binary.

> 🧯 The backup is only as good as where you keep it. Same laptop = no backup. Good homes: an encrypted USB stick in a drawer, your password manager's secure file storage, or printed on paper (see `paperkey` in the [side quests](side-quests.md)).

## 2.4 Fire drill: prove the backup works

A backup you've never restored is a hope, not a backup. Restore it into a **throwaway** GnuPG home so your real keyring isn't touched:

```bash

export DRILL=$(mktemp -d) #makes a random tmp file

gpg --homedir $DRILL --import $VAULT/secret-$STUDENT.asc     # let's get our certificate copied into the tmp folder

gpg --homedir $DRILL --list-secret-keys                      # same fingerprint as before? If so, nice!!!

gpg --homedir $DRILL --import $VAULT/revoke-$STUDENT.asc     # import the revocation certificate 


gpg --homedir $DRILL --list-secret-keys                      # same command as before, but something's different now that we revoked...
gpgconf --homedir $DRILL --kill gpg-agent && rm -r $DRILL    # end the drill
```

Your real key is untouched: `gpg --list-keys $STUDENT_EMAIL` shows no `[revoked]`.

## 🏁 Check

```bash
make verify-insure
```

🏅 **Insured**, plus 🔮 rune fragment 2.

<details><summary>🤔 Think about it</summary>

* Why can't you just make a revocation certificate later, when you need it?
* Your backup is protected by your passphrase. So why keep it off your laptop *and* out of git anyway?
* What would you do differently for a key that protects something truly important? (Hint: the primary key can live offline and only subkeys on your laptop. See the side quests.)
</details>

➡️ [Quest 3: The handshake](3-handshake.md)
