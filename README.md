<p align="center">
  <img src="docs/icon.png" width="96" height="96" alt="Keypace icon">
</p>

<h1 align="center">Keypace</h1>

<p align="center">
  Take a 15-second typing test on iPhone and practice the keys that slow you down.
</p>

<p align="center">
  <a href="https://github.com/x0arch/keypace/releases/latest/download/keypace.ipa"><b>Download IPA</b></a> ·
  <a href="#install">How to sign</a> ·
  <a href="https://github.com/x0arch/keypace/releases">All downloads</a>
</p>

<p align="center">iPhone · iOS 17+ · Unsigned IPA, requires your own signature</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="LICENSE">License</a> ·
  <a href="https://github.com/x0arch/keypace/issues">Report an issue</a>
</p>

<p align="center">
  <img src="docs/screenshots/test.png" width="42%" alt="Timed typing test">
  <img src="docs/screenshots/stats.png" width="42%" alt="Typing speed and session history">
</p>

## Features

- **Modes:** Time (`15`, `30`, `60`, `120` s) and Words (`10`, `25`, `50`, `100`).
- **Scoring:** Net WPM counts correct words and the spaces after them. At timeout a correct prefix of the last word also counts (typing `tra` for `train` adds three characters). An incorrect partial word adds zero to net WPM. Input at or after the deadline is ignored. Raw WPM, keystroke accuracy and consistency are tracked separately.
- **Display & Motion:** `tape` and `lines` text layouts driven by additive `CASpringAnimation` motion, smooth caret (`line`, `block`, `under`), optional live WPM/progress counter, font sizes (`24`, `28`, `32`), dark and OLED black (`#000`) themes.
- **Languages & Adaptive Training (10):** English, Russian, German, French, Spanish, Italian, Portuguese, Polish, Ukrainian, and Turkish — all supporting 3-drill calibration, per-key accuracy and mistake weight tracking, weak-key focus drills, level/XP progression, auto mode, and full alphabet mastery completion.
- **Feedback:** CoreHaptics keypress vibration toggle and built-in key sound profiles (`off`, `click`, `soft`).
- **Stats & Export:** Personal bests split by `words` / `time`, period filters (`day`, `week`, `month`, `all time`), separate `tests` / `training` session history, and one-tap CSV export (`ShareLink`) with formula-injection protection.
- **Local-only Security:** Zero network permissions or analytics; preferences and session history stay on-device encrypted at rest with iOS `NSFileProtectionComplete` (`.completeFileProtection`) and bounded JSON reads (`16 MiB` limit).

<details>
<summary>Preview the layout and theme settings</summary>

<img src="docs/screenshots/settings.png" width="320" alt="Keypace settings">

</details>

## Install

1. Download the [unsigned IPA](https://github.com/x0arch/keypace/releases/latest/download/keypace.ipa) to Files on your iPhone.
2. In a configured signing app such as AltStore or SideStore, open **My Apps**, tap **+** and select `keypace.ipa`. Let the app sign and install Keypace.
3. Open Keypace, choose **Time → 15 s** and start typing. Check your result in Stats. History stays on this device.

The v1.5 download reports version 1.4 (build 5) in its app metadata.

<details>
<summary>Build with Xcode and XcodeGen</summary>

```bash
brew install xcodegen
xcodegen generate
open keypace.xcodeproj
```

</details>

## License & Assets

- **Source code:** [MIT](LICENSE)
- **Bundled fonts:** `JetBrains Mono` and `Lexend Deca` (SIL Open Font License 1.1)
