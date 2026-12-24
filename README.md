## flutter_makefile

![version][version_badge]
![coverage][coverage_badge]
[![style: very good analysis][very_good_analysis_badge]][very_good_analysis_link]
[![License: MIT][license_badge]][license_link]

A CLI tool to generate a **Makefile** for Flutter applications (`flutter_app`) and pure Dart CLI projects (`dart_cli`).

---

## Requirements

- Dart SDK
- `make` (the CLI will check and provide installation instructions if not found)

## Getting Started 🚀

If the CLI application is available on [pub](https://pub.dev), activate globally via:

```sh
dart pub global activate flutter_makefile
```

Or locally via:

```sh
dart pub global activate --source=path <path to this package>
```

## Usage

```sh
# Show available init profiles
$ flutter_makefile init --help

# Initialize a Flutter app project (Makefile, package.json, .releaserc.json, scripts/update_version.sh)
$ flutter_makefile init flutter_app

# Initialize a Flutter app with custom app name
$ flutter_makefile init flutter_app --app-name my_awesome_app

# Initialize a pure Dart CLI project (Makefile only, TARGET=bin/my_tool.dart)
$ flutter_makefile init dart_cli --app-name my_tool

# Initialize with custom output directory
$ flutter_makefile init flutter_app --output /path/to/project

# Force overwrite existing profile files
$ flutter_makefile init dart_cli --force

# Show CLI version
$ flutter_makefile --version

# Show usage help
$ flutter_makefile --help
```

### Init Command

The `init` command requires a profile subcommand (`flutter_app` or `dart_cli`). It checks if `make` is installed on your system and provides installation instructions if needed.

#### `flutter_makefile init flutter_app`

Generates `Makefile`, `.releaserc.json`, and `scripts/update_version.sh`, and ensures `package.json` defines the `release` and `release:dry` scripts along with `semantic-release` `devDependencies` for a Flutter application:
- When `package.json` is absent, generates it with the `release` and `release:dry` scripts and `semantic-release` devDependencies (run `make npm-install` to install them).
- When `package.json` already exists, adds only the missing `release` / `release:dry` keys under `scripts` (creating `scripts` if absent) and the missing `semantic-release` packages under `devDependencies` (skipping packages already listed in `dependencies` or `devDependencies` and preserving existing versions, custom fields, and custom scripts), even with `--force`.

**Generated Makefile includes:**
- ✅ `make help` listing all available targets
- ✅ Configurable build flavors and targets
- ✅ Support for Android (APK/AAB) and iOS (IPA) builds
- ✅ Firebase App Distribution integration
- ✅ TestFlight distribution support
- ✅ Package publishing to pub.dev
- ✅ Asset generation (icons, splash screens)
- ✅ Testing and code generation utilities
- ✅ Compatible with or without FVM

**Generated package.json includes:**
- ✅ Semantic-release configuration
- ✅ Conventional commit support
- ✅ Automated version management
- ✅ Changelog generation
- ✅ GitHub release automation

#### `flutter_makefile init dart_cli`

Generates `Makefile`, `.releaserc.json`, `scripts/update_version.sh`, and ensures `package.json` defines the `release` and `release:dry` scripts along with `semantic-release` `devDependencies` for a pure Dart CLI project:
- When `package.json` is absent, generates it with the `release` and `release:dry` scripts and `semantic-release` devDependencies (run `make npm-install` to install them).
- When `package.json` already exists, adds only the missing `release` / `release:dry` keys under `scripts` (creating `scripts` if absent) and the missing `semantic-release` packages under `devDependencies` (skipping packages already listed in `dependencies` or `devDependencies` and preserving existing versions, custom fields, and custom scripts), even with `--force`.

**Generated Makefile includes:**
- `make help` - List available targets
- `make clean` - Remove `.dart_tool/` and `build/`
- `make get` - Fetch Dart dependencies (`dart pub get`)
- `make upgrade` - Upgrade Dart dependencies (`dart pub upgrade --major-versions`)
- `make run` - Run `bin/<app-name>.dart` (default `bin/app.dart`, overridable via `TARGET=...`)
- `make build-runner` - Run `dart run build_runner build --delete-conflicting-outputs`
- `make build-runner-watch` - Run `dart run build_runner watch --delete-conflicting-outputs`
- `make test` - Run `dart test`
- `make test-coverage` - Run `dart test --coverage=coverage`
- `make npm-install` - Install npm dependencies (`npm install`)
- `make release` - Run semantic-release (`GITHUB_TOKEN=$(shell gh auth token) npm run release`)
- `make release-dry` - Dry run semantic-release (`GITHUB_TOKEN=$(shell gh auth token) npm run release:dry`)
- `make deploy-dry-run` - Validate package before publishing (`dart pub publish --dry-run`)
- `make deploy` - Publish package to pub.dev (`dart pub publish`)

> Note: `make release` and `make release-dry` require `semantic-release` to be installed and configured (run `make npm-install` when `package.json` was generated or updated with dependencies) and an authenticated `gh` CLI for `GITHUB_TOKEN`.
> To migrate an existing `dart_cli` project, run `flutter_makefile init dart_cli --force` with the same `--app-name` / `--output` options: missing `release` / `release:dry` scripts and `semantic-release` `devDependencies` are added to `package.json` without overwriting existing fields, versions, or custom scripts, **but `--force` overwrites `Makefile`, `.releaserc.json`, and `scripts/update_version.sh`** (preserve any custom edits beforehand).

**Options (available on both subcommands):**
- `--output, -o` - Specify output directory (default: current directory)
- `--app-name, -n` - App name for `package.json` (`flutter_app`) or `bin/<app-name>.dart` entrypoint (`dart_cli`, default: `"app"`)
- `--force, -f` - Overwrite existing files generated by the selected profile (except `package.json`, which only receives missing `release` / `release:dry` scripts and missing `semantic-release` `devDependencies`)

**Examples:**
```sh
# Flutter app
cd my_flutter_project
flutter_makefile init flutter_app --app-name my_awesome_app
make help
make npm-install
make run

# Dart CLI
cd my_dart_cli
flutter_makefile init dart_cli --app-name my_tool
make help
make get
make run
```

## Running Tests with coverage 🧪

To run all unit tests use the following command:

```sh
$ dart pub global activate coverage 1.15.0
$ dart test --coverage=coverage
$ dart pub global run coverage:format_coverage --lcov --in=coverage --out=coverage/lcov.info
```

To view the generated coverage report you can use [lcov](https://github.com/linux-test-project/lcov)
.

```sh
# Generate Coverage Report
$ genhtml coverage/lcov.info -o coverage/

# Open Coverage Report
$ open coverage/index.html
```

## Available Makefile Commands (`flutter_app`) 📋

### Help
- `make help` - Show all available targets

### Setup & Dependencies
- `make clean` - Clean build artifacts
- `make get` - Get Flutter dependencies
- `make pod-install` - Install iOS pods
- `make upgrade` - Upgrade Flutter dependencies

### Running
- `make run` - Run app (optionally with FLAVOR and TARGET)

### Code Generation
- `make build-runner` - Run build_runner to generate code
- `make build-runner-watch` - Watch mode for build_runner
- `make gen-assets` - Generate assets using FlutterGen

### Testing
- `make test` - Run all tests
- `make test-coverage` - Generate test coverage report

### Asset Generation
- `make icon-launcher` - Generate launcher icons
- `make splash-screen` - Generate splash screen

### Localization
- `make intl-utils` - Generate localization files
- `make purge-unused-l10n` - Remove unused localization keys

### Release Management
- `make npm-install` - Install npm dependencies
- `make release` - Create a new release
- `make release-dry` - Dry run of release

### Builds
- `make build-aab` - Build Android App Bundle
- `make build-apk` - Build Android APK
- `make build-ipa` - Build iOS IPA

### Distribution
- `make upload-apk-to-appdistrib` - Upload APK to Firebase App Distribution
- `make upload-aab-to-appdistrib` - Upload AAB to Firebase App Distribution
- `make upload-aab-to-playstore` - Upload AAB to Play Store
- `make upload-ipa-to-appdistrib` - Upload IPA to Firebase App Distribution
- `make upload-ipa-to-testflight` - Upload IPA to TestFlight

### Package Publishing
- `make deploy-dry-run` - Validate package before publishing
- `make deploy` - Publish package to pub.dev

---

[version_badge]: https://img.shields.io/badge/version-2.1.0-blue.svg
[coverage_badge]: coverage_badge.svg
[license_badge]: https://img.shields.io/badge/license-MIT-blue.svg
[license_link]: https://opensource.org/licenses/MIT
[very_good_analysis_badge]: https://img.shields.io/badge/style-very_good_analysis-B22C89.svg
[very_good_analysis_link]: https://pub.dev/packages/very_good_analysis
