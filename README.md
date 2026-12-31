<p align="center">
  <img src="assets/icon/app_icon.png" alt="Omni icon" width="96" />
</p>

<h1 align="center">Omni Mobile</h1>

<p align="center">
  An offline-first health and lifestyle tracker for Android and iOS, built with Flutter.
</p>

Omni keeps personal health data on the device. It combines a home health score, a 3D human atlas with 20 organ trackers, daily habit tools, medical utilities, an AI assistant, and printable doctor dossiers. One Flutter codebase covers Android, iOS, and the extra desktop targets.

## Screenshots

All screenshots were captured from the Android release build on an emulator.

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/mobile-home.png" width="220" alt="Home dashboard" /><br />Home</td>
    <td align="center"><img src="docs/screenshots/mobile-body.png" width="220" alt="3D body map" /><br />Body map</td>
    <td align="center"><img src="docs/screenshots/mobile-smart.png" width="220" alt="Synergy dashboard" /><br />Synergy</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/mobile-lifestyle.png" width="220" alt="Lifestyle hub" /><br />Lifestyle</td>
    <td align="center"><img src="docs/screenshots/mobile-medical.png" width="220" alt="Medical tools" /><br />Medical tools</td>
    <td align="center"><img src="docs/screenshots/mobile-quicklog.png" width="220" alt="Quick Log HUD" /><br />Quick Log</td>
  </tr>
</table>

## Features

- **Home dashboard.** Health score computed from the latest water, blood pressure, glucose, sleep, and activity readings, with focus profiles and daily streaks.
- **Body and organ tracking.** A 3D human atlas with 20 organ trackers, including glucose, blood pressure, water, sleep, weight, activity, dental, liver, digestive, skin, vision, hearing, bladder, nails, and reproductive health.
- **Lifestyle tools.** Habit streaks, caffeine, salt and sugar, hygiene, barbershop, forgetfulness, stress, hand therapy, hair, and growth trackers.
- **Medical tools.** Pill tracker, doctor appointments, lab results, insulin rotator, foot diary, smart alerts, and a notification center.
- **AI assistant.** Chat with OpenAI, Anthropic, or Google models. Tool actions cover logging, reports, and MCP access, with an Omni CLI screen and an AI tools screen.
- **Doctor dossiers.** Clinical PDF reports in all eight app languages. Persian and Arabic are shaped and laid out right to left, and CJK scripts use bundled fonts, so reports print without missing glyphs while offline.
- **Local sync.** Two-way LAN sync with Omni Desktop, plus encrypted export and import through `.omnivault` files and a Google Drive backup service.
- **Android integration.** Home screen widget, quick settings tile, app shortcuts, Health Connect bridge, and native reminder notifications.
- **Privacy first.** Data stays in local storage unless the user exports it or enables sync.

## Languages

The interface and reports support English, Persian, Arabic, German, Turkish, Chinese, Japanese, and Korean. Persian and Arabic switch the layout to right to left.

| Language | Code | Direction |
| --- | --- | --- |
| English | `en` | LTR |
| Persian | `fa` | RTL |
| Arabic | `ar` | RTL |
| German | `de` | LTR |
| Turkish | `tr` | LTR |
| Chinese | `zh` | LTR |
| Japanese | `ja` | LTR |
| Korean | `ko` | LTR |

## Requirements

- Flutter 3.19 or newer with Dart 3.3 or newer
- Android Studio and the Android SDK for Android builds
- Xcode for iOS builds (macOS only)

## Getting started

```bash
flutter pub get
flutter run
```

Run on a specific target with `flutter run -d android`, `flutter run -d ios`, or another device id from `flutter devices`.

### Release builds

```bash
# Android APK
flutter build apk --release

# Android App Bundle
flutter build appbundle --release

# iOS (macOS only)
flutter build ios --release
```

On Windows, use `flutter build apk --release` from Git Bash or PowerShell. The signed APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Project structure

```
lib/
  app.dart                     MaterialApp, theme, and locale wiring
  main.dart                    Entry point
  core/
    agent/                     Omni CLI and local tool agent
    bridge/                    Platform bridge for Android integrations
    i18n/                      Translations for eight languages
    models/                    Data models
    services/                  Sync, reports, PDF, reminders, backups
    storage/                   SharedPreferences wrapper
  features/
    ai/                        AI chat, AI tools, Omni CLI
    body/                      Body map and organ navigation
    extra/                     Extra tools hub
    health/                    Health overview and scores
    home/                      Dashboard
    lifestyle/                 Lifestyle hub
    medical/                   Medical tools hub
    quick_log/                 Quick Log HUD
    settings/                  Settings and appearance
    shell/                     Navigation shell
    smart/                     Synergy and dossier views
    trackers/                  Organ and lifestyle tracker screens
  theme/                       Colors, typography, ThemeController
  widgets/                     Shared components
assets/
  anatomy/                     3D anatomy models
  fonts/                       Bundled Noto, Droid, and Nanum fonts
  icon/                        Launcher icon sources
  licenses/
android/                       Android project, wear module, native receivers
ios/                           iOS project
test/                          Widget and unit tests
docs/screenshots/              README screenshots
```

## Development

```bash
flutter analyze
flutter test
dart format .
```

The test suite runs offline with `flutter test --no-pub` when package resolution is already cached.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before you open a pull request. Security issues go through [SECURITY.md](SECURITY.md), not public issues.

## License

MIT. See [LICENSE](LICENSE).
