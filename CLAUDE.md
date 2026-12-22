# FormatMatch

Menu bar app for macOS 15.4+ on Apple silicon. It removes formatting from copied text. Swift 6, AppKit, SwiftPM, no dependencies, no Xcode project.

## Commands

```bash
swift format lint --strict --recursive Package.swift Sources Tests scripts
scripts/test.sh                  # swift test, also with only the Command Line Tools
scripts/build-app.sh             # dist/FormatMatch.app, ad-hoc signed
scripts/package-release.sh       # unsigned zip and release notes in dist/
scripts/compare-apps.sh A B      # 0 identical, 1 different, 2 only the signature differs
scripts/check-signature.sh APP   # release signature: right team, notarized, sandbox only
scripts/sign-release.sh TAG PROFILE  # run by the signer: signs the CI build, uploads it to the draft
swift scripts/make-icon.swift    # redraws Resources/AppIcon.icns and docs/images/icon.png
```

Run lint, tests and the build before every commit.

## Architecture

- `Sources/FormatMatchCore`: logic with tests. `ClipboardCleaner` decides what to clean and writes plain text back. `KeyCombo` is a shortcut and its stored form.
- `Sources/FormatMatch`: the app. `AppDelegate` owns the menu and connects the parts. `ClipboardWatcher` polls the change counter every 0.75 s. `HotKeyCenter` registers the global shortcut through Carbon, which needs no Accessibility permission. `SettingsWindow` and `ShortcutRecorder` are the settings UI.

## Rules

- Tests use private pasteboards, never `NSPasteboard.general`. That is the user's real clipboard.
- Pasteboard tests run serialized. `NSPasteboard` crashes or mixes up contents when several threads use it.
- Never clear the clipboard without the replacement text in hand. A denied read returns nil, and the copy must survive it.
- Check the types before reading the text. Skip files and the `org.nspasteboard` marker types.
- The sandbox is the only entitlement. `build-app.sh` fails on any other. The app makes no network connections.
- No SwiftUI `@State`. It is a macro, and the Command Line Tools do not include its plugin.
- The same source and Xcode must give the same bytes. Do not add timestamps, local paths or build numbers to the app. CI builds it twice and compares.
- Never log clipboard contents.

## Release

1. Set the version in `Resources/Info.plist` (two keys) and add a `## X.Y.Z (date)` section to `CHANGELOG.md`. Update the version in the README commands.
2. Merge to `main` and wait for CI.
3. Push a signed tag: `git tag -s vX.Y.Z -m "FormatMatch X.Y.Z"`.
4. `release.yml` builds through `ci.yml`, creates a draft, and waits for approval in the `release` environment.
5. The signer runs `scripts/sign-release.sh vX.Y.Z PROFILE` in a clone of the tag. Artifacts expire after 14 days.
6. Approve the run. It checks that the signed app is the build of the same run plus a valid signature, attests the zip, runs `verify-release.sh` on it, and publishes.

Never publish a draft by hand: that skips the checks. The signer must sign the CI build, never a rebuild. The team ID is in `check-signature.sh`. Published releases are immutable: a mistake needs a new version.

To change the Xcode version, edit `.xcode-version`. The runner's default Xcode must be the same version, because the second CI build uses `/Applications/Xcode.app`.
