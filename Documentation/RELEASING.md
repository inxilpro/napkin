# Releasing Napkin

Releases are cut by pushing a `vX.Y.Z` tag. `.github/workflows/release.yml` type-checks the
Blood source, builds `Napkin.app` with `scripts/build-app.sh`, signs it with the Developer ID
certificate, notarizes and staples it, and publishes a DMG, a zip, and a signed Sparkle
`appcast.xml` to the GitHub Release for that tag.

```sh
git tag v0.1.0 && git push origin v0.1.0
```

## How the app is built

Napkin is written in [Blood](https://blood-lang.org) and draws its window with Blood's `pkg/ui`.
There is no Xcode project. `scripts/build-app.sh` compiles `napkin.main` with the Blood version
pinned as `toolchain` in `package.blood`, wraps the binary in a bundle with `mac/Info.plist`,
embeds `Sparkle.framework`, and signs every nested component inside-out. The hardened runtime is
on and the app is not sandboxed. Both workflows run on GitHub's `macos-26` image; Blood needs
Apple silicon, macOS 15 or later, and Clang 16 or later.

## Updates: Sparkle

Blood has no update mechanism for apps: `blood update` updates only the compiler, and Blood's
own command-line tools ship through Anomaly's release service and Homebrew. Napkin therefore
uses Sparkle, like Blink, Ant Farm, and Security Groupie. `mac/updater_mac.m` loads
`Sparkle.framework` from the bundle at launch, starts `SPUStandardUpdaterController`, and adds
**Check for Updates…** to the app menu. A bare `blood build` binary has no framework beside it
and simply runs without an updater.

`mac/Info.plist` sets:

```
SUFeedURL = https://github.com/inxilpro/napkin/releases/latest/download/appcast.xml
```

GitHub's `releases/latest/download/<asset>` URL redirects to that asset on the **latest**
release, so each release's `appcast.xml` only describes the newest version. The release
workflow refuses to publish when `SUFeedURL` does not point at the repository it runs in.

- Marking an older release as "latest" in the GitHub UI would serve its older appcast; don't.
- Pre-releases are never "latest", so a pre-release tag is not offered to users.

The Sparkle version is `SPARKLE_VERSION` in `scripts/build-app.sh`; the release workflow uses the
`generate_appcast` from that same download.

## Repository secrets

The names match Blink's, Ant Farm's, and Security Groupie's, so the same values work here. Set
each under Settings → Secrets and variables → Actions, or with `gh`:

```sh
gh secret set MACOS_CERTIFICATE_P12       # base64 of the Developer ID Application .p12
gh secret set MACOS_CERTIFICATE_PASSWORD  # the .p12 export password
gh secret set KEYCHAIN_PASSWORD           # any random string, e.g. `uuidgen`
gh secret set APPLE_TEAM_ID               # Apple Developer Team ID
gh secret set ASC_KEY_ID                  # App Store Connect API key ID
gh secret set ASC_ISSUER_ID               # App Store Connect API issuer ID
gh secret set ASC_PRIVATE_KEY             # contents of the AuthKey_XXXX.p8 file
gh secret set SPARKLE_PRIVATE_KEY         # Sparkle EdDSA private key (the shared key; see below)
```

`KEYCHAIN_PASSWORD` protects only the throwaway keychain a single CI run creates. The workflow
checks that every signature carries `APPLE_TEAM_ID`. `GITHUB_TOKEN` is provided automatically;
`permissions: contents: write` lets it create the release. No App Store Connect app record is
needed for Developer ID notarization.

## The Sparkle key

`SUPublicEDKey` in `mac/Info.plist` is the shared key that Blink, Ant Farm, and Security Groupie
also use (`bA1sl1HrvwpXicvAwazlXX2ntAhNY+EnDGZWLl26il4=`), so their `SPARKLE_PRIVATE_KEY` value
works here unchanged. Confirm it matches before the first release:

```sh
Sparkle-2.11.0/bin/generate_keys -p
# must print: bA1sl1HrvwpXicvAwazlXX2ntAhNY+EnDGZWLl26il4=
```

One leaked private key could sign updates for every app that shares it. To give Napkin its own
key, do it **before the first release**; installed copies only accept updates signed with the
key they shipped with:

```sh
Sparkle-2.11.0/bin/generate_keys --account napkin        # prints the public key for SUPublicEDKey
Sparkle-2.11.0/bin/generate_keys --account napkin -x napkin-sparkle-key.txt
gh secret set SPARKLE_PRIVATE_KEY < napkin-sparkle-key.txt
```
