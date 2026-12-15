# keypace

<p align="left">
  <img src="keypace/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="72" height="72" alt="keypace icon">
</p>

Take a 15-second typing test on your iPhone, see which keys slow you down, then practice them in a focused drill. Your history stays on the device.

## Screenshots

| Test | Stats | Settings |
|---|---|---|
| ![Test screen](docs/screenshots/test.png) | ![Stats screen](docs/screenshots/stats.png) | ![Settings screen](docs/screenshots/settings.png) |

## Features

- **Modes:** Time (`15`, `30`, `60`, `120` s) and Words (`10`, `25`, `50`, `100`).
- **Scoring:** Net WPM counts correct words and the spaces after them. At timeout a correct prefix of the last word also counts (typing `tra` for `train` adds three characters). An incorrect partial word adds zero to net WPM. Input at or after the deadline is ignored. Raw WPM, keystroke accuracy and consistency are tracked separately.
- **Display & Motion:** `tape` and `lines` text layouts driven by additive `CASpringAnimation` motion, smooth caret (`line`, `block`, `under`), optional live WPM/progress counter, font sizes (`24`, `28`, `32`), dark and OLED black (`#000`) themes.
- **Languages & Adaptive Training (10):** English, Russian, German, French, Spanish, Italian, Portuguese, Polish, Ukrainian, and Turkish — all supporting 3-drill calibration, per-key accuracy and mistake weight tracking, weak-key focus drills, level/XP progression, auto mode, and full alphabet mastery completion.
- **Feedback:** CoreHaptics keypress vibration toggle and built-in key sound profiles (`off`, `click`, `soft`).
- **Stats & Export:** Personal bests split by `words` / `time`, period filters (`day`, `week`, `month`, `all time`), separate `tests` / `training` session history, and one-tap CSV export (`ShareLink`) with formula-injection protection.
- **Local-only Security:** Zero network permissions or analytics; preferences and session history stay on-device encrypted at rest with iOS `NSFileProtectionComplete` (`.completeFileProtection`) and bounded JSON reads (`16 MiB` limit).

## Install

Requires iOS 17.0+. Download `keypace.ipa` from [Releases](https://github.com/x0arch/keypace/releases) and sideload it with AltStore, SideStore, TrollStore, or another signer.

To build from source (Xcode + [XcodeGen](https://github.com/yonaskolb/XcodeGen)):

```bash
brew install xcodegen
xcodegen generate
open keypace.xcodeproj
```

## License & Assets

- **Source code:** [MIT](LICENSE)
- **Bundled fonts:** `JetBrains Mono` and `Lexend Deca` (SIL Open Font License 1.1)
