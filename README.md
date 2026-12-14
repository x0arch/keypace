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

## Build & Sideloading

### Local Xcode Build

Supports iOS 17.0+ (uses Liquid Glass on iOS 26 and `.ultraThinMaterial` fallback on iOS 17–18). Building requires Xcode on macOS with the `iOS 26.0` SDK and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
xcodegen generate
open keypace.xcodeproj
```

### Scoring tests

Choose an iPhone simulator in Xcode and press Cmd+U. The tests advance a simulated clock across the deadline without waiting for a real timer.

### GitHub Actions (Unsigned IPA)

The included workflow ([`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml)) runs the scoring tests on an iPhone simulator and builds an unsigned release `keypace.ipa` artifact on `macos-26` on push to `main` or manual `workflow_dispatch`. Pushing a `v*` tag (for example `v1.0`) also attaches `keypace.ipa` to the corresponding GitHub Release automatically.

## License & Assets

- **Source code:** [MIT](LICENSE)
- **Bundled fonts:** `JetBrains Mono` and `Lexend Deca` (SIL Open Font License 1.1)
