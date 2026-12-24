## [2.1.1](https://github.com/alpha-sow/flutter_makefile/compare/v2.1.0...v2.1.1) (2026-12-24)


### Bug Fixes

* **init:** add missing semantic-release dependencies ([533bc68](https://github.com/alpha-sow/flutter_makefile/commit/533bc683c516678b272a1d25f9269c246a695b2b))

# [2.1.0](https://github.com/alpha-sow/flutter_makefile/compare/v2.0.2...v2.1.0) (2026-12-24)


### Features

* **init:** generate release files for Dart CLI projects ([58015d8](https://github.com/alpha-sow/flutter_makefile/commit/58015d8fe94d0f53469d337ea3e1a3a026515bce))

## [2.0.2](https://github.com/alpha-sow/flutter_makefile/compare/v2.0.1...v2.0.2) (2026-12-24)


### Bug Fixes

* **release:** keep the CLI version in sync with the package ([c017b1a](https://github.com/alpha-sow/flutter_makefile/commit/c017b1a8b57cab16f9fe75a9d4301da21d7cbb20))

## [2.0.1](https://github.com/alpha-sow/flutter_makefile/compare/v2.0.0...v2.0.1) (2026-12-24)


### Bug Fixes

* **init:** add missing release scripts for both profiles ([c5cc9ba](https://github.com/alpha-sow/flutter_makefile/commit/c5cc9baf199740fa30e231bb8abeb289dd0197f2))
* **version:** sync generated version with pubspec ([91c79f5](https://github.com/alpha-sow/flutter_makefile/commit/91c79f569c6c0497a686e542cef681266a1942a7))

# [2.0.0](https://github.com/alpha-sow/flutter_makefile/compare/v1.0.2...v2.0.0) (2026-12-24)


* feat(init)!: add Flutter and Dart CLI project profiles ([5bbb7fb](https://github.com/alpha-sow/flutter_makefile/commit/5bbb7fb4a3d22ae553b1793b11e280d1b779a710))
* build(deps)!: update dependencies for Dart 3.14 ([bc657fa](https://github.com/alpha-sow/flutter_makefile/commit/bc657fa19f3a27c9808c07c99763e006c3aabc62))


### Features

* **init:** add release and publishing targets for dart_cli ([62d3bcd](https://github.com/alpha-sow/flutter_makefile/commit/62d3bcda173a78c7eca88d240a0eeb9a5950a779))


### BREAKING CHANGES

* init now requires the flutter_app or dart_cli subcommand. Replace bare init with init flutter_app to retain the previous Flutter setup, and pass initialization options after the subcommand.
* Dart 3.12.0 or later is now required.

## [1.0.2](https://github.com/alpha-sow/flutter_makefile/compare/v1.0.1...v1.0.2) (2025-10-18)


### Bug Fixes

* Refactor version update scripts to handle build number extraction and incrementing more robustly ([a8d2fe7](https://github.com/alpha-sow/flutter_makefile/commit/a8d2fe7c14bcae0f25a41eb4ea18ea7bdb68a49d))

## [1.0.1](https://github.com/alpha-sow/flutter_makefile/compare/v1.0.0...v1.0.1) (2025-10-18)


### Bug Fixes

* Update version in pubspec.yaml to correct format ([8b9e66a](https://github.com/alpha-sow/flutter_makefile/commit/8b9e66ae8aceacc950b27a5407e27867ea297dde))

# 1.0.0 (2025-10-18)


### Features

* Add flutter_makefile CLI tool with init and update commands ([c6ea34d](https://github.com/alpha-sow/flutter_makefile/commit/c6ea34dfc48dea375f7e351846f99de23f01104e))
* Add initial changelog for flutter_makefile CLI tool ([3c91ff9](https://github.com/alpha-sow/flutter_makefile/commit/3c91ff9f08485c01dafb1d3c2fd10694d410bdfd))
* Add Makefile and package.json for project setup and configuration ([6ab042b](https://github.com/alpha-sow/flutter_makefile/commit/6ab042b48946f2d95765d0e348d456aed9c71ded))
* Add MIT License to the project ([d89e036](https://github.com/alpha-sow/flutter_makefile/commit/d89e036f8246e05460d7448ca78c19f583beb647))
* Add semantic release configuration and update version script for automated versioning ([5828ba9](https://github.com/alpha-sow/flutter_makefile/commit/5828ba93667c5bee8bf4559b476782a90554e1c5))
* Add version badge to README for better visibility of project version ([f53e403](https://github.com/alpha-sow/flutter_makefile/commit/f53e403c59234dd0e6bff39b6242cde9c89db0f3))
* Enhance project initialization with semantic-release support and versioning scripts ([a044a79](https://github.com/alpha-sow/flutter_makefile/commit/a044a7964a8586fdaf26798ca5ddd989c488fb42))
* Improve formatting in Makefile and package.json templates for better readability ([5cfec4b](https://github.com/alpha-sow/flutter_makefile/commit/5cfec4b808e130d702f354ced7a194d48db8b7a7))
* Update Makefile and README for improved command consistency and add package publishing commands ([008f8b6](https://github.com/alpha-sow/flutter_makefile/commit/008f8b68b23be6c5111674d1782e0b6dbbf13790))
* Update project description and metadata in pubspec.yaml ([2d619bb](https://github.com/alpha-sow/flutter_makefile/commit/2d619bb2272d1545a59cc3ec7a3704a399de23cc))

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.0.1] - 2025-10-18

### Added
- Initial release of flutter_makefile CLI tool
- `init` command to generate Makefile and package.json for Flutter projects
- `update` command to update the CLI tool to the latest version
- Automatic update checking and notifications
- Shell completion support
- Verbose logging option for debugging
- Version flag to display current CLI version

[0.0.1]: https://github.com/alpha-sow/flutter_makefile/releases/tag/v0.0.1
