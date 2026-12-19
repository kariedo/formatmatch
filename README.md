<p align="center"><img src="docs/images/icon.png" width="128" alt="FormatMatch icon"></p>

# FormatMatch

A Mac menu bar app that removes formatting from the text you copy.

[![CI](https://github.com/kariedo/formatmatch/actions/workflows/ci.yml/badge.svg)](https://github.com/kariedo/formatmatch/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/kariedo/formatmatch)](https://github.com/kariedo/formatmatch/releases/latest)

Copy text from a web page, paste it into your document, and the fonts and colors come along. FormatMatch strips them from the clipboard, so the text takes the style of the place you paste it.

I had used an Intel-only utility for this for years. It needed Rosetta, and Apple is retiring Rosetta, so I rewrote the idea as a small native app.

## Install

You need a Mac with Apple silicon and macOS 15.4 or later.

1. Download the zip from the [latest release](https://github.com/kariedo/formatmatch/releases/latest).
2. [Verify it](#verify-the-download). A clipboard app sees everything you copy, so check this one before you open it.
3. Unzip it and move FormatMatch to `/Applications`.
4. Open it. macOS will refuse, because I have no Apple Developer account and the app is not notarized. Go to System Settings > Privacy & Security, scroll down, and click Open Anyway.
5. If macOS asks whether FormatMatch may paste from other apps, allow it.

You can also [build it yourself](#build-from-source). macOS does not block an app you built on the same Mac.

## Use

Copy and paste as you always do. FormatMatch cleans the clipboard within about a second of each copy.

The menu bar icon turns the app on and off. Settings can start it at login, hide the icon, and set a keyboard shortcut for on and off. If you hide the icon, open FormatMatch again to get back to Settings.

<img src="docs/images/settings.png" width="460" alt="The FormatMatch settings window">

## Verify the download

You need the [GitHub CLI](https://cli.github.com), signed in to any GitHub account. Run this in the folder with the zip:

```bash
gh release verify-asset v0.1.0 FormatMatch-0.1.0.zip --repo kariedo/formatmatch

gh attestation verify FormatMatch-0.1.0.zip --repo kariedo/formatmatch \
  --source-ref refs/tags/v0.1.0 \
  --signer-workflow kariedo/formatmatch/.github/workflows/release.yml \
  --deny-self-hosted-runners
```

The first command checks that the zip is the file GitHub locked when I published the release. I cannot swap the file or move the tag after that. The second checks that the [release workflow](.github/workflows/release.yml) ran on a GitHub machine at this tag and signed this exact zip. The signature is in the public [Sigstore](https://www.sigstore.dev) log.

Those two checks still ask you to trust GitHub's build machine. To drop that too, rebuild the app and compare:

```bash
git clone https://github.com/kariedo/formatmatch.git
cd formatmatch
scripts/verify-release.sh v0.1.0
```

The script runs both checks, builds the tag from source, and compares your app with the released one byte by byte. It needs the Xcode version in [.xcode-version](.xcode-version). Read the script first; it is short.

CI builds each version twice, in separate jobs and folders, and fails if one byte differs. So far only GitHub's machines have reproduced the release build. `codesign` is part of macOS, so a different macOS version may produce a different signature around the same code. The script tells you if that happens.

## Privacy

- The app has no network access. It runs in the macOS App Sandbox without a network entitlement, so macOS blocks connections in both directions.
- It does not store or log what you copy. It saves four settings: on or off, icon, shortcut on or off, and the shortcut.
- It checks every 0.75 seconds whether the clipboard changed, and reads the text only after a change.

You can check the first point on the app itself. The sandbox must be the only entitlement in the list:

```bash
codesign -d --entitlements - /Applications/FormatMatch.app
```

## Limits

- All formatting goes, including links and tables.
- Spreadsheet cells, shapes and slides often include a plain text copy. FormatMatch keeps only that text. To copy them whole, turn the app off and leave it off until you have pasted.
- When you turn the app on, it also cleans what you copied while it was off.
- FormatMatch leaves files, images without text, and items that password managers mark as hidden as they are.
- There are no automatic updates. Watch the repository for releases if you want to hear about new ones.

## Build from source

The Command Line Tools are enough (`xcode-select --install`).

```bash
scripts/test.sh
scripts/build-app.sh
```

The app is in `dist/FormatMatch.app`.

## License

[MIT](LICENSE)
