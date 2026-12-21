# Contributing to Omni — Flutter

Thank you for your interest in contributing to Omni! This guide will help you get started.

## 📋 Table of Contents

- [Code of Conduct](#code-of-conduct)
- [Getting Started](#getting-started)
- [Development Workflow](#development-workflow)
- [Pull Request Process](#pull-request-process)
- [Coding Standards](#coding-standards)
- [Adding New Features](#adding-new-features)
- [Reporting Bugs](#reporting-bugs)

## Code of Conduct

Please read our [Code of Conduct](CODE_OF_CONDUCT.md) before contributing. We are committed to providing a welcoming and inclusive experience for everyone.

## Getting Started

### Prerequisites

- Flutter SDK 3.3+
- Dart SDK (included with Flutter)
- Android Studio or VS Code with Flutter extension
- Git

### Setup

1. **Fork** the repository on GitHub
2. **Clone** your fork locally:
   ```bash
   git clone https://github.com/your-username/omni-flutter.git
   cd omni-flutter
   ```
3. **Get** dependencies:
   ```bash
   flutter pub get
   ```
4. **Run** the app:
   ```bash
   flutter run
   ```
5. Create a **feature branch** from `main`:
   ```bash
   git checkout -b feature/your-feature-name
   ```

## Development Workflow

### Branch Naming

Use descriptive branch names:
- `feature/add-new-tracker` — New features
- `fix/fix-glucose-chart` — Bug fixes
- `docs/update-readme` — Documentation
- `refactor/cleanup-storage` — Code refactoring

### Commit Messages

Write clear, concise commit messages:
```
feat: add growth tracker screen

- Added GrowthTrackerScreen with height/weight logging
- Integrated with existing tracker pattern
- Added translation keys for all 5 languages
```

**Format**: `type: description`

**Types**:
- `feat` — New feature
- `fix` — Bug fix
- `docs` — Documentation
- `style` — Formatting (no code change)
- `refactor` — Code restructuring
- `test` — Adding tests
- `chore` — Build/tooling changes

### Code Style

- Follow the [Dart style guide](https://dart.dev/guides/language/effective-dart/style)
- Use `flutter analyze` to check for issues
- Use `dart format` to format code
- Keep translations in sync across all 5 languages

### Testing Locally

```bash
# Analyze code
flutter analyze

# Run tests
flutter test

# Run on specific device
flutter run -d <device-id>

# Run in release mode
flutter run --release
```

## Pull Request Process

### Before Submitting

1. **Analyze** your code:
   ```bash
   flutter analyze
   ```
2. **Format** your code:
   ```bash
   dart format .
   ```
3. **Test** your changes on at least one platform
4. **Update documentation** if adding new features

### PR Template

When creating a PR, include:

- **Summary**: What does this PR do?
- **Changes**: List of specific changes
- **Screenshots**: Before/after visuals (if applicable)
- **Testing**: How was this tested?
- **Related Issues**: Link any related issues

### Review Process

1. Submit your PR with a clear title and description
2. Wait for CI checks to pass (analyze, test)
3. Address review feedback promptly
4. Once approved, a maintainer will merge your PR

## Coding Standards

### Widget Structure

```dart
// Good: Reusable widget with proper state management
class MyWidget extends StatelessWidget {
  final String title;
  final VoidCallback onTap;
  
  const MyWidget({
    super.key,
    required this.title,
    required this.onTap,
  });
  
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    
    return OmniCard(
      onTap: onTap,
      child: Text(
        title,
        style: TextStyle(color: c.textPrimary),
      ),
    );
  }
}
```

### State Management

- Use `Provider` for global state (theme, locale)
- Use `StatefulWidget` for screen-specific local state
- Persist data with `LocalStore` wrapper

### Styling

- Use the shared color palette from `context.colors`
- Follow existing spacing and typography patterns
- Use `Theme.of(context)` for Material theme properties

### Navigation

- Use named routes or direct widget navigation
- Keep navigation logic in screen components
- Use `Navigator.push` for screen transitions

## Adding New Features

### Adding a New Tracker Screen

1. **Copy** an existing tracker (e.g., `glucose_tracker_screen.dart`)
2. **Define** storage key:
   ```dart
   static const String _storeKey = 'omni_xxx';
   ```
3. **Create** data model class
4. **Implement** load/persist via `LocalStore`
5. **Add** to `tracker_router.dart` (for organs) or wire into hub screen
6. **Add** translation keys to all 5 language files
7. **Test** on device

### Adding New Translation Keys

1. Add keys to `lib/core/i18n/translations_en.dart`
2. Add same keys to all other language files (`fa`, `de`, `tr`, `ar`)
3. Use `context.t()` extension in widgets:
   ```dart
   Text(context.t('my.new.key'))
   ```

## Reporting Bugs

### Bug Report Template

Use the GitHub issue template for bug reports. Include:

- **Device**: Phone model and OS version
- **Flutter Version**: `flutter --version`
- **Steps to Reproduce**: Clear, numbered steps
- **Expected Behavior**: What should happen
- **Actual Behavior**: What actually happens
- **Screenshots**: If applicable

### Feature Requests

Use the feature request template. Include:

- **Problem**: What problem does this solve?
- **Solution**: Proposed solution
- **Alternatives**: Other solutions considered
- **Additional Context**: Mockups, examples, etc.

## ❓ Questions?

- **GitHub Discussions**: Ask questions and discuss ideas
- **Issues**: Report bugs or request features

## 📚 Resources

- [Flutter Docs](https://docs.flutter.dev/)
- [Dart Docs](https://dart.dev/guides)
- [Provider Package](https://pub.dev/packages/provider)
- [Flutter Widget Catalog](https://docs.flutter.dev/ui/widgets)

---

Thank you for contributing to Omni! 🎉
