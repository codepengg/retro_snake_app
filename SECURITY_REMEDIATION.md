# Security Remediation — Leaked Keystore Credentials

> **Status: NOT YET REMEDIATED.** This document describes an active credential
> exposure and the steps required to close it. No files have been changed.

## Summary

The file `.env` at the repository root is **tracked in git** and contains the
Android release keystore password and key alias in plaintext:

```
keystorePassword=<redacted — see the file>
keystoreAlias=<redacted — see the file>
```

- Introduced in commit `04f721f` ("Add initial project files, including
  environment configuration, privacy policy, and Android/iOS setup").
- `.env` is **not** listed in `.gitignore`, so it will keep being committed.
- The repository has a remote at `https://github.com/codepengg/retro_snake_app.git`.
  If that remote is public, these credentials must be treated as compromised.

## Impact

The password alone cannot sign an APK — an attacker also needs the `.jks`
keystore file, which is not in the repository. But:

- If the `.jks` is ever leaked, shared, or backed up somewhere less protected,
  the password is already public and offers no remaining defence.
- Anyone able to sign as your upload key can publish an app update that Google
  Play will accept as genuinely yours.
- Git history is permanent and widely mirrored (forks, clones, GitHub's own
  caches, code-search indexes). Deleting the file from `HEAD` does not remove it.

## Note on the existing setup

The Gradle build does **not** read `.env`. `android/app/build.gradle.kts`
correctly loads `android/key.properties`, which is untracked, and
`android/key.properties.example` already documents the right pattern:

> `# Do NOT commit your real keystore or key.properties with secrets.`

So `.env` is a redundant leftover. Removing it costs nothing functionally.

## Remediation steps

Run these in order. Steps 1–2 are the important ones.

### 1. Rotate the credential

Changing the password on the existing keystore:

```sh
keytool -storepasswd -keystore /path/to/release.jks
keytool -keypasswd  -keystore /path/to/release.jks -alias <your-alias>
```

Then update `android/key.properties` with the new values.

If the repository is or ever was public, also treat the **key itself** as
compromised and request an upload key reset:
<https://support.google.com/googleplay/android-developer/answer/9842756>
Enrolling in **Play App Signing** is the durable fix — Google holds the app
signing key, and a leaked upload key can then be reset without bricking updates.

### 2. Stop tracking the file

```sh
git rm --cached .env
printf '\n# Secrets\n.env\n*.jks\n*.keystore\nandroid/key.properties\n' >> .gitignore
git commit -m "chore: stop tracking .env; ignore secrets"
```

### 3. Purge from history (destructive — coordinate first)

```sh
# Back up first.
git clone --mirror https://github.com/codepengg/retro_snake_app.git backup.git

pip install git-filter-repo
git filter-repo --invert-paths --path .env

git push --force --all
git push --force --tags
```

**Consequences:** every commit SHA after `04f721f` changes. Open PRs must be
recreated; anyone with a clone must re-clone. Forks are *not* rewritten, and
GitHub may retain unreferenced objects — which is exactly why step 1 (rotation)
is what actually closes the exposure, not step 3.

### 4. Prevent recurrence

- Add a pre-commit secret scanner (`gitleaks`, `detect-secrets`, or
  `ggshield`).
- Enable GitHub push protection / secret scanning on the repository.
- Keep the `key.properties` + `key.properties.example` pattern; never add a
  second secrets file.

## Checklist

- [ ] Keystore password rotated
- [ ] Play App Signing enrolled / upload key reset requested (if repo is public)
- [ ] `.env` removed from tracking and added to `.gitignore`
- [ ] History purged and force-pushed (optional, coordinate with collaborators)
- [ ] Secret scanning enabled
