# Contributing to Omni Mobile

Read this guide before you open a pull request. It covers setup, code style, and the review flow.

## Code of conduct

All contributors follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Setup

1. Install Flutter 3.19 or newer and the Android SDK. Xcode is needed for iOS builds.
2. Fork and clone the repository.
3. Install dependencies:

```bash
flutter pub get
```

4. Run the app on a connected device or emulator:

```bash
flutter run
```

## Branch naming

Use a short prefix that describes the change:

- `feature/add-tracker`
- `fix/glucose-chart`
- `docs/update-readme`
- `refactor/storage-wrapper`

## Commit messages

Use the `type: summary` form. Keep the summary in the imperative mood.

```
feat: add growth tracker screen

Add height and weight logging with local persistence and translation
keys for all eight languages.
```

Common types are `feat`, `fix`, `docs`, `style`, `refactor`, `test`, and `chore`.

## Code style

- Follow the Dart style guide and run `dart format .` before you commit.
- Run `flutter analyze` and keep the output clean.
- Use `LocalStore` for persistence and the shared theme tokens for colors and spacing.
- Add every new translation key to all eight files in `lib/core/i18n/`.
- Keep screens free of hardcoded user-facing text.

## Checks

```bash
flutter analyze
flutter test
dart format --output=none --set-exit-if-changed lib test
```

Test your change on at least one platform before you open the pull request. Report which target you used.

## Pull requests

Include these items in the description:

- What the change does and why
- A short list of the main edits
- Screenshots for visible interface changes
- Test steps and the device or emulator used
- Linked issues, when they exist

CI runs the checks on every pull request. Review feedback should be addressed in the same branch.

## Reporting issues

Use the GitHub issue forms. A bug report should include the device, OS version, Flutter version, reproduction steps, expected behavior, and actual behavior. Security reports go through [SECURITY.md](SECURITY.md).
