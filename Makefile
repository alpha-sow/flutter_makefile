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
TARGET ?= bin/app.dart

.PHONY: help clean get upgrade run build-runner build-runner-watch test test-coverage npm-install release release-dry deploy-dry-run deploy

# ====================================================================================================
# HELP
# ====================================================================================================

help:
	@echo "Available targets:"
	@echo "  help                Show this help message"
	@echo "  clean               Remove .dart_tool/ and build/"
	@echo "  get                 Get Dart dependencies"
	@echo "  upgrade             Upgrade Dart dependencies (--major-versions)"
	@echo "  run                 Run CLI entrypoint ($(TARGET))"
	@echo "  build-runner        Run build_runner build"
	@echo "  build-runner-watch  Run build_runner watch"
	@echo "  test                Run Dart tests"
	@echo "  test-coverage       Run Dart tests with coverage data in coverage/"
	@echo "  npm-install         Install npm dependencies"
	@echo "  release             Run semantic-release"
	@echo "  release-dry         Dry run semantic-release"
	@echo "  deploy-dry-run      Validate package before publishing"
	@echo "  deploy              Publish package to pub.dev"

# ====================================================================================================
# SETUP & DEPENDENCIES
# ====================================================================================================

clean:
	rm -rf .dart_tool build

get:
	$(DART) pub get

upgrade:
	$(DART) pub upgrade --major-versions

# ====================================================================================================
# RUNNING
# ====================================================================================================

run:
	$(DART) run $(TARGET)

# ====================================================================================================
# CODE GENERATION
# ====================================================================================================

build-runner:
	$(DART) run build_runner build --delete-conflicting-outputs

build-runner-watch:
	$(DART) run build_runner watch --delete-conflicting-outputs

# ====================================================================================================
# TESTING
# ====================================================================================================

test:
	$(DART) test

test-coverage:
	$(DART) test --coverage=coverage

# ====================================================================================================
# RELEASE MANAGEMENT
# ====================================================================================================

npm-install:
	npm install

release:
	GITHUB_TOKEN=$(shell gh auth token) npm run release

release-dry:
	GITHUB_TOKEN=$(shell gh auth token) npm run release:dry

# ====================================================================================================
# PACKAGE PUBLISHING
# ====================================================================================================

deploy-dry-run: ## Validate package before publishing
	$(DART) pub publish --dry-run || [ $$? -eq 65 ]

deploy: ## Publish package to pub.dev
	$(DART) pub publish
