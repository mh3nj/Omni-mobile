# Omni — Flutter

<p align="center">
  <img src="assets/icon/app_icon.png" alt="Omni Logo" width="120" />
</p>

<p align="center">
  <strong>Complete Health & Lifestyle Tracker</strong><br/>
  A cross-platform mobile application built with Flutter
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#getting-started">Getting Started</a> •
  <a href="#architecture">Architecture</a> •
  <a href="#contributing">Contributing</a> •
  <a href="#license">License</a>
</p>

---

## 🌟 Overview

Omni is a comprehensive health and lifestyle tracking application that helps users monitor and improve their well-being across four pillars: **Home Dashboard**, **Body & Organ Health**, **Lifestyle & Habits**, and **Medical Tools**. Built with Flutter for beautiful, natively compiled applications on mobile, web, and desktop from a single codebase.

## ✨ Features

### 🏠 Home Dashboard
- **Health Score** — Real-time composite health score computed from glucose, blood pressure, water intake, sleep, and activity data
- **Habit Streak** — Track consecutive days of healthy habits
- **Quick Stats** — At-a-glance metrics for water, sleep, activity, and streaks
- **Personalized Greetings** — Time-of-day aware welcome messages

### 🫀 Body & Organ Health
- **Interactive Body Map** — Custom-painted human silhouette with 16 clickable organs
- **Per-Organ Trackers** — Glucose, blood pressure, water, sleep, weight, activity, dental, liver, digestive, food, nails, bladder, skin, vision, hearing, and reproductive health
- **Live Status Indicators** — Color-coded health indicators (good/warn/bad) based on latest readings

### 🌿 Lifestyle & Habits
- **Habit Tracker** — Daily habit streaks (smoking, alcohol, fast food, meditation, reading, sports)
- **Caffeine Tracker** — Monitor daily caffeine intake
- **Salt & Sugar Tracker** — Track dietary intake
- **Hygiene Tracker** — Daily hygiene routines
- **Barbershop Tracker** — Hair care scheduling
- **Forgetfulness Tracker** — Cognitive health monitoring
- **Anti-Stress Hub** — Stress management sessions
- **Hand Therapy** — Hand exercise tracking
- **Hair Checker** — Hair health monitoring
- **Bone Cracking** — Joint mobility tracking
- **Growth Tracker** — Physical development monitoring

### 🏥 Medical Tools
- **Pill Tracker** — Medication reminders and logging
- **Doctor Appointments** — Appointment scheduling and history
- **Lab Results** — Test result tracking and history
- **Insulin Rotator** — Injection site rotation management
- **Foot Diary** — Foot health monitoring
- **Smart Alerts** — Intelligent health alerts from existing data
- **Voice Log** — Quick-action voice-style logging
- **Notification Center** — Centralized health notifications
- **Local Backup** — Full data export/import to device
- **Cloud Backup** — Clipboard-based data sharing

### 🌍 Additional Features
- **5-Language Support** — English, Persian (Farsi), German, Turkish, Arabic
- **RTL Support** — Automatic right-to-left layout for Persian and Arabic
- **Dark Mode** — Full dark theme with system preference detection
- **Offline-First** — All data stored locally with SharedPreferences

## 🚀 Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.3+
- [Dart SDK](https://dart.dev/get-dart) (included with Flutter)
- [Android Studio](https://developer.android.com/studio) (for Android builds)
- [Xcode](https://developer.apple.com/xcode/) (for iOS builds, macOS only)

### Installation

```bash
# Clone the repository
git clone https://github.com/your-username/omni-flutter.git
cd omni-flutter

# Get dependencies
flutter pub get

# Generate app icons (optional)
dart run flutter_launcher_icons

# Run the app
flutter run
```

### Running on Devices

```bash
# List available devices
flutter devices

# Run on Android
flutter run -d android

# Run on iOS (macOS only)
flutter run -d ios

# Run on Chrome (web)
flutter run -d chrome

# Run on macOS desktop (macOS only)
flutter run -d macos

# Run on Windows desktop
flutter run -d windows

# Run on Linux desktop
flutter run -d linux
```

### Building for Production

```bash
# Build Android APK
flutter build apk --release

# Build Android App Bundle
flutter build appbundle --release

# Build iOS (macOS only)
flutter build ios --release

# Build Web
flutter build web --release

# Build macOS desktop (macOS only)
flutter build macos --release

# Build Windows desktop
flutter build windows --release

# Build Linux desktop
flutter build linux --release
```

## 📁 Project Structure

```
├── lib/
│   ├── app.dart                     # MaterialApp configuration
│   ├── main.dart                    # App entry point
│   ├── core/
│   │   ├── i18n/                    # Internationalization (609 keys × 5 languages)
│   │   │   ├── translations_en.dart
│   │   │   ├── translations_fa.dart
│   │   │   ├── translations_de.dart
│   │   │   ├── translations_tr.dart
│   │   │   ├── translations_ar.dart
│   │   │   └── app_localizations.dart
│   │   ├── models/                  # Data models (organs, tools)
│   │   └── storage/                 # SharedPreferences wrapper
│   ├── features/
│   │   ├── ai/                      # AI Chat interface
│   │   ├── body/                    # Body map & organ navigation
│   │   │   ├── body_map_screen.dart
│   │   │   └── widgets/
│   │   ├── extra/                   # Extra tools hub
│   │   ├── home/                    # Dashboard home screen
│   │   ├── lifestyle/               # Lifestyle tools hub
│   │   ├── medical/                 # Medical tools hub
│   │   ├── settings/                # App settings
│   │   ├── shell/                   # Navigation shell (app bar + tabs)
│   │   └── trackers/                # 38+ individual tracker screens
│   ├── theme/                       # Design tokens & ThemeController
│   │   ├── app_colors.dart
│   │   ├── app_theme.dart
│   │   └── theme_controller.dart
│   └── widgets/                     # Shared component kit
│       ├── omni_card.dart
│       ├── section_teaser.dart
│       └── stat_card.dart
├── assets/
│   ├── anatomy/                     # Body map assets
│   └── icon/                        # App icon assets
├── android/                         # Native Android project
├── ios/                             # Native iOS project
├── web/                             # Web project
├── macos/                           # macOS desktop project
├── windows/                         # Windows desktop project
├── linux/                           # Linux desktop project
└── pubspec.yaml                     # Flutter project configuration
```

## 🏗️ Architecture

### Design Principles

- **Offline-First** — All data persists locally via SharedPreferences; no server dependency
- **Shared Design System** — Identical design tokens, terminology, and UX patterns across web, Flutter, and React Native implementations
- **Widget-Driven** — Flutter's widget composition model for reusable, composable UI
- **State Management** — Simple, standard Provider pattern for state management

### Navigation

```
MaterialApp
└── AppShell (Scaffold)
    ├── AppBar (top navigation)
    ├── Body (tab content)
    │   ├── HomeScreen
    │   ├── BodyMapScreen
    │   ├── LifestyleHubScreen
    │   ├── MedicalToolsScreen
    │   └── ExtraHubScreen
    └── BottomNavigationBar (tab switching)
```

### State Management

- **Provider Pattern** — Theme and locale state via `ChangeNotifierProvider`
- **Local State** — Each screen manages its own data via `StatefulWidget`
- **SharedPreferences** — Persistent storage with typed wrappers (`LocalStore.instance.getList`, `setList`, etc.)

### Theming

The design system uses a neutral graphite + signature teal palette:
- **Brand Color**: `#1F9D78` (teal)
- **Surfaces**: Light gray → dark charcoal for dark mode
- **Typography**: Google Fonts (Poppins for headings, Inter for body)
- **Gradients**: Brand gradient for hero cards

## 🌐 Internationalization

Omni supports 5 languages with 609 translation keys:

| Language | Code | RTL |
|----------|------|-----|
| English | `en` | ❌ |
| Persian (Farsi) | `fa` | ✅ |
| German | `de` | ❌ |
| Turkish | `tr` | ❌ |
| Arabic | `ar` | ✅ |

RTL languages automatically mirror the layout using Flutter's `Directionality` widget.

## 🧪 Development

### Adding a New Tracker

1. Copy an existing tracker screen (e.g., `glucose_tracker_screen.dart`)
2. Define the storage key: `const storeKey = 'omni_xxx'`
3. Create the data model class
4. Implement load/persist via `LocalStore`
5. Add to `tracker_router.dart` (for organs) or wire into hub screen
6. Add translation keys to all 5 language files

### Code Quality

```bash
# Analyze code
flutter analyze

# Run tests
flutter test

# Format code
dart format .
```

### Generating App Icons

```bash
dart run flutter_launcher_icons
```

## 📦 Tech Stack

| Technology | Purpose |
|------------|---------|
| [Flutter](https://flutter.dev/) | Cross-platform UI framework |
| [Dart](https://dart.dev/) | Programming language |
| [Provider](https://pub.dev/packages/provider) | State management |
| [SharedPreferences](https://pub.dev/packages/shared_preferences) | Local persistence |
| [Google Fonts](https://pub.dev/packages/google_fonts) | Typography |
| [intl](https://pub.dev/packages/intl) | Date/number formatting |

## 📄 License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.

## 🤝 Contributing

Contributions are welcome! Please read our [Contributing Guide](CONTRIBUTING.md) first.

---

<p align="center">
  Built with ❤️ using Flutter
</p>
