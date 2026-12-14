# keypace

<p align="left">
  <img src="keypace/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="72" height="72" alt="keypace icon">
</p>

A minimal native iOS typing speed test and adaptive drill trainer built with SwiftUI and UIKit, zero third-party dependencies, and a 120Hz ProMotion typing pipeline.

## Screenshots

| Test | Stats | Settings |
|---|---|---|
| ![Test screen](docs/screenshots/test.png) | ![Stats screen](docs/screenshots/stats.png) | ![Settings screen](docs/screenshots/settings.png) |

## Features

- **Modes:** Time (`15`, `30`, `60`, `120` s) and Words (`10`, `25`, `50`, `100`).
- **Scoring:** Monkeytype-compatible net WPM (fully correct words and spaces only), Raw WPM, keystroke accuracy, and Kogasa (`tanh`) consistency.
- **Display & Motion:** `tape` and `lines` text layouts driven by additive `CASpringAnimation` motion, smooth caret (`line`, `block`, `under`), optional live WPM/progress counter, font sizes (`24`, `28`, `32`), dark and OLED black (`#000`) themes.
- **Languages & Adaptive Training (10):** English, Russian, German, French, Spanish, Italian, Portuguese, Polish, Ukrainian, and Turkish — all supporting 3-drill calibration, per-key accuracy and mistake weight tracking, weak-key focus drills, level/XP progression, auto mode, and full alphabet mastery completion.
- **Feedback:** CoreHaptics keypress vibration toggle and built-in key sound profiles (`off`, `click`, `soft`).
- **Stats & Export:** Personal bests split by `words` / `time`, period filters (`day`, `week`, `month`, `all time`), separate `tests` / `training` session history, and one-tap CSV export (`ShareLink`) with formula-injection protection.
- **Local-only Security:** Zero network permissions or analytics; preferences and session history stay on-device encrypted at rest with iOS `NSFileProtectionComplete` (`.completeFileProtection`) and bounded JSON reads (`16 MiB` limit).

## Build & Sideloading

### Local Xcode Build

Supports iOS 17.0+ (uses Liquid Glass on iOS 26 and `.ultraThinMaterial` fallback on iOS 17–18). Building requires Xcode on macOS with the `iOS 26.0` SDK and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
xcodegen generate
open keypace.xcodeproj
```

### GitHub Actions (Unsigned IPA)

The included workflow ([`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml)) builds an unsigned release `keypace.ipa` artifact on `macos-26` on push to `main` or manual `workflow_dispatch`. Pushing a `v*` tag (for example `v1.0`) also attaches `keypace.ipa` to the corresponding GitHub Release automatically.

## License & Assets

- **Source code:** [MIT](LICENSE)
- **Bundled fonts:** `JetBrains Mono` and `Lexend Deca` (SIL Open Font License 1.1)
