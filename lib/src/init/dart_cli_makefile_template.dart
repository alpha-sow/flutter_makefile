/// Le modèle de Makefile pour les projets Dart CLI.
const dartCliMakefileTemplate = '''
# ====================================================================================================
# Dart CLI Project - Makefile
# ====================================================================================================
# Makefile for pure Dart CLI project
# ====================================================================================================

# ====================================================================================================
# CONFIGURATION
# ====================================================================================================

# Dart command - can be overridden via environment variables or command line
# Example: make test DART="fvm dart"
DART ?= dart

# CLI entrypoint - can be overridden via command line
# Example: make run TARGET=bin/other.dart
TARGET ?= bin/{{APP_NAME}}.dart

.PHONY: help clean get upgrade run build-runner build-runner-watch test test-coverage npm-install release release-dry deploy-dry-run deploy

# ====================================================================================================
# HELP
# ====================================================================================================

help:
\t@echo "Available targets:"
\t@echo "  help                Show this help message"
\t@echo "  clean               Remove .dart_tool/ and build/"
\t@echo "  get                 Get Dart dependencies"
\t@echo "  upgrade             Upgrade Dart dependencies (--major-versions)"
\t@echo "  run                 Run CLI entrypoint (\$(TARGET))"
\t@echo "  build-runner        Run build_runner build"
\t@echo "  build-runner-watch  Run build_runner watch"
\t@echo "  test                Run Dart tests"
\t@echo "  test-coverage       Run Dart tests with coverage data in coverage/"
\t@echo "  npm-install         Install npm dependencies"
\t@echo "  release             Run semantic-release"
\t@echo "  release-dry         Dry run semantic-release"
\t@echo "  deploy-dry-run      Validate package before publishing"
\t@echo "  deploy              Publish package to pub.dev"

# ====================================================================================================
# SETUP & DEPENDENCIES
# ====================================================================================================

clean:
\trm -rf .dart_tool build

get:
\t\$(DART) pub get

upgrade:
\t\$(DART) pub upgrade --major-versions

# ====================================================================================================
# RUNNING
# ====================================================================================================

run:
\t\$(DART) run \$(TARGET)

# ====================================================================================================
# CODE GENERATION
# ====================================================================================================

build-runner:
\t\$(DART) run build_runner build --delete-conflicting-outputs

build-runner-watch:
\t\$(DART) run build_runner watch --delete-conflicting-outputs

# ====================================================================================================
# TESTING
# ====================================================================================================

test:
\t\$(DART) test

test-coverage:
\t\$(DART) test --coverage=coverage

# ====================================================================================================
# RELEASE MANAGEMENT
# ====================================================================================================

npm-install:
\tnpm install

release:
\tGITHUB_TOKEN=\$(shell gh auth token) npm run release

release-dry:
\tGITHUB_TOKEN=\$(shell gh auth token) npm run release:dry

# ====================================================================================================
# PACKAGE PUBLISHING
# ====================================================================================================

deploy-dry-run: ## Validate package before publishing
\t\$(DART) pub publish --dry-run || [ \$\$? -eq 65 ]

deploy: ## Publish package to pub.dev
\t\$(DART) pub publish
''';
