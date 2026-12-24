import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:flutter_makefile/src/command_runner.dart';
import 'package:flutter_makefile/src/commands/init_command.dart';
import 'package:flutter_makefile/src/init/package_json_template.dart';
import 'package:flutter_makefile/src/version.dart';
import 'package:mason_logger/mason_logger.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as path;
import 'package:pub_updater/pub_updater.dart';
import 'package:test/test.dart';

class _MockLogger extends Mock implements Logger {}

class _MockProgress extends Mock implements Progress {}

class _MockPubUpdater extends Mock implements PubUpdater {}

void main() {
  group('InitCommand', () {
    late Logger logger;
    late PubUpdater pubUpdater;
    late InitCommand initCommand;
    late FlutterMakefileCommandRunner runner;
    late Directory tempDir;
    late List<String> infoLogs;

    setUp(() async {
      logger = _MockLogger();
      pubUpdater = _MockPubUpdater();
      infoLogs = [];

      when(
        () => pubUpdater.getLatestVersion(any()),
      ).thenAnswer((_) async => packageVersion);
      when(() => logger.progress(any())).thenReturn(_MockProgress());
      when(() => logger.info(any())).thenAnswer((invocation) {
        final message = invocation.positionalArguments.first as String?;
        if (message != null) infoLogs.add(message);
      });
      when(() => logger.success(any())).thenReturn(null);
      when(() => logger.detail(any())).thenReturn(null);
      when(() => logger.warn(any())).thenReturn(null);
      when(() => logger.err(any())).thenReturn(null);

      initCommand = InitCommand(logger: logger);
      runner = FlutterMakefileCommandRunner(
        logger: logger,
        pubUpdater: pubUpdater,
      );
      tempDir = await Directory.systemTemp.createTemp('init_command_test_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('has expected name, description, and subcommands', () {
      expect(initCommand.name, equals('init'));
      expect(
        initCommand.description,
        equals(
          'Initialize a project with a Makefile (flutter_app or dart_cli)',
        ),
      );
      expect(
        initCommand.subcommands.keys,
        unorderedEquals(['flutter_app', 'dart_cli']),
      );
    });

    group('subcommand validation and help', () {
      test(
        'returns usage error with choices when subcommand is missing',
        () async {
          final result = await runner.run(['init']);

          expect(result, equals(ExitCode.usage.code));
          verify(
            () => logger.err(any(that: contains('Missing subcommand'))),
          ).called(1);
          final output = infoLogs.join('\n');
          expect(output, contains('flutter_app'));
          expect(output, contains('dart_cli'));
          expect(tempDir.listSync(), isEmpty);
        },
      );

      test(
        'returns usage error with choices when subcommand is unknown',
        () async {
          final result = await runner.run(['init', 'unknown_profile']);

          expect(result, equals(ExitCode.usage.code));
          verify(
            () => logger.err(
              any(that: contains('Could not find a subcommand named')),
            ),
          ).called(1);
          final output = infoLogs.join('\n');
          expect(output, contains('flutter_app'));
          expect(output, contains('dart_cli'));
          expect(tempDir.listSync(), isEmpty);
        },
      );

      test('prints choices and exits with success on init --help', () async {
        final result = await runner.run(['init', '--help']);

        expect(result, equals(ExitCode.success.code));
        final output = infoLogs.join('\n');
        expect(output, contains('flutter_app'));
        expect(output, contains('dart_cli'));
        expect(tempDir.listSync(), isEmpty);
      });

      test('prints subcommand usage on init flutter_app --help', () async {
        final result = await runner.run(['init', 'flutter_app', '--help']);

        expect(result, equals(ExitCode.success.code));
        expect(infoLogs.join('\n'), contains('--output'));
      });
    });

    group('init flutter_app', () {
      test(
        'generates all 4 files with defaults and make help first in recap',
        () async {
          final result = await runner.run([
            'init',
            'flutter_app',
            '--output',
            tempDir.path,
          ]);

          expect(result, equals(ExitCode.success.code));

          final makefileFile = File(path.join(tempDir.path, 'Makefile'));
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'));
          final releasercFile = File(
            path.join(tempDir.path, '.releaserc.json'),
          );
          final updateVersionFile = File(
            path.join(tempDir.path, 'scripts', 'update_version.sh'),
          );

          expect(makefileFile.existsSync(), isTrue);
          expect(packageJsonFile.existsSync(), isTrue);
          expect(releasercFile.existsSync(), isTrue);
          expect(updateVersionFile.existsSync(), isTrue);

          if (Platform.isLinux || Platform.isMacOS) {
            final mode = updateVersionFile.statSync().mode;
            expect(mode & 0x49, isNonZero);
          }

          final makefile = makefileFile.readAsStringSync();
          // clean reste la première cible par défaut de Flutter.
          final firstTarget = RegExp(
            '^[a-z][a-z0-9-]*:',
            multiLine: true,
          ).firstMatch(makefile);
          expect(firstTarget?.group(0), equals('clean:'));
          expect(makefile, contains('help:'));
          expect(makefile, contains('build-apk:'));
          expect(makefile, contains('release:'));

          final packageJson =
              jsonDecode(packageJsonFile.readAsStringSync())
                  as Map<String, dynamic>;
          expect(packageJson['name'], equals('app'));
          expect(packageJson['version'], equals('1.0.0'));
          expect(
            packageJson['description'],
            equals('Flutter mobile application'),
          );
          expect(
            packageJson['scripts'],
            equals({
              'release': 'semantic-release --no-ci',
              'release:dry': 'semantic-release --dry-run --no-ci',
            }),
          );

          final firstStep = infoLogs.firstWhere((line) => line.contains('1. '));
          expect(firstStep, contains('make help'));
          expect(infoLogs.join('\n'), contains('make npm-install'));
        },
      );

      test(
        'supports aliases -o, -n, -f without Dart name restriction',
        () async {
          final result = await runner.run([
            'init',
            'flutter_app',
            '-o',
            tempDir.path,
            '-n',
            'my-flutter-app',
          ]);

          expect(result, equals(ExitCode.success.code));
          final pkg = File(
            path.join(tempDir.path, 'package.json'),
          ).readAsStringSync();
          expect(pkg, contains('"name": "my-flutter-app"'));
        },
      );

      test(
        'fails before writing any file on collision without --force',
        () async {
          final releasercFile = File(path.join(tempDir.path, '.releaserc.json'))
            ..writeAsStringSync('existing');

          final result = await runner.run([
            'init',
            'flutter_app',
            '-o',
            tempDir.path,
          ]);

          expect(result, equals(ExitCode.usage.code));
          verify(
            () => logger.err(
              '.releaserc.json already exists at ${releasercFile.path}. '
              'Use --force to overwrite.',
            ),
          ).called(1);
          expect(
            File(path.join(tempDir.path, 'Makefile')).existsSync(),
            isFalse,
          );
          expect(
            File(path.join(tempDir.path, 'package.json')).existsSync(),
            isFalse,
          );
          expect(releasercFile.readAsStringSync(), equals('existing'));
        },
      );

      test(
        'overwrites Makefile, .releaserc.json and update_version.sh with '
        '--force while preserving package.json',
        () async {
          final makefileFile = File(path.join(tempDir.path, 'Makefile'))
            ..writeAsStringSync('old');
          final releasercFile = File(path.join(tempDir.path, '.releaserc.json'))
            ..writeAsStringSync('old releaserc');
          final scriptsDir = Directory(path.join(tempDir.path, 'scripts'))
            ..createSync(recursive: true);
          final updateVersionFile = File(
            path.join(scriptsDir.path, 'update_version.sh'),
          )..writeAsStringSync('# old');
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync(
              jsonEncode({
                'name': 'existing_flutter',
                'private': true,
                'scripts': {
                  'release': 'custom-release --flag',
                  'lint': 'flutter analyze',
                },
              }),
            );

          final result = await runner.run([
            'init',
            'flutter_app',
            '-o',
            tempDir.path,
            '-n',
            'ignored-name',
            '-f',
          ]);

          expect(result, equals(ExitCode.success.code));
          expect(
            makefileFile.readAsStringSync(),
            contains('FLUTTER ?= flutter'),
          );
          expect(
            releasercFile.readAsStringSync(),
            isNot(equals('old releaserc')),
          );
          expect(
            updateVersionFile.readAsStringSync(),
            isNot(equals('# old')),
          );
          expect(
            jsonDecode(packageJsonFile.readAsStringSync()),
            equals({
              'name': 'existing_flutter',
              'private': true,
              'scripts': {
                'release': 'custom-release --flag',
                'lint': 'flutter analyze',
                'release:dry': 'semantic-release --dry-run --no-ci',
              },
              'devDependencies': packageJsonReleaseDevDependencies,
            }),
          );
          expect(
            infoLogs.join('\n'),
            contains(
              'package.json (added scripts: release:dry; '
              'added devDependencies: '
              '${packageJsonReleaseDevDependencies.keys.join(', ')})',
            ),
          );
          expect(infoLogs.join('\n'), contains('make npm-install'));
        },
      );

      test(
        'does not treat existing package.json as collision and adds missing '
        'scripts and devDependencies when neither key exists',
        () async {
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync('{"name": "existing_app", "keep": true}');

          final result = await runner.run([
            'init',
            'flutter_app',
            '-o',
            tempDir.path,
            '-n',
            'other-app',
          ]);

          expect(result, equals(ExitCode.success.code));
          expect(
            File(path.join(tempDir.path, 'Makefile')).existsSync(),
            isTrue,
          );
          expect(
            File(path.join(tempDir.path, '.releaserc.json')).existsSync(),
            isTrue,
          );
          expect(
            File(
              path.join(tempDir.path, 'scripts', 'update_version.sh'),
            ).existsSync(),
            isTrue,
          );
          final updated =
              jsonDecode(packageJsonFile.readAsStringSync())
                  as Map<String, dynamic>;
          expect(
            updated,
            equals({
              'name': 'existing_app',
              'keep': true,
              'scripts': {
                'release': 'semantic-release --no-ci',
                'release:dry': 'semantic-release --dry-run --no-ci',
              },
              'devDependencies': packageJsonReleaseDevDependencies,
            }),
          );
          expect(
            infoLogs.join('\n'),
            contains(
              'package.json (added scripts: release, release:dry; '
              'added devDependencies: '
              '${packageJsonReleaseDevDependencies.keys.join(', ')})',
            ),
          );
          expect(infoLogs.join('\n'), contains('make npm-install'));
        },
      );

      test(
        'completes missing devDependencies when release scripts already exist '
        'while preserving custom versions, deduplicating dependencies, and '
        'staying idempotent',
        () async {
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync(
              jsonEncode({
                'name': 'existing_flutter',
                'scripts': {
                  'release': 'custom-release',
                  'release:dry': 'custom-release-dry',
                },
                'dependencies': {
                  'semantic-release': '^24.0.0',
                  'runtime-pkg': '^1.0.0',
                },
                'devDependencies': {
                  '@semantic-release/changelog': '^6.1.0',
                  'eslint': '^9.0.0',
                },
              }),
            );

          final firstResult = await runner.run([
            'init',
            'flutter_app',
            '-o',
            tempDir.path,
          ]);
          expect(firstResult, equals(ExitCode.success.code));

          final addedKeys = [
            for (final key in packageJsonReleaseDevDependencies.keys)
              if (key != 'semantic-release' &&
                  key != '@semantic-release/changelog')
                key,
          ];
          final expectedDevDeps = {
            '@semantic-release/changelog': '^6.1.0',
            'eslint': '^9.0.0',
            for (final key in addedKeys)
              key: packageJsonReleaseDevDependencies[key]!,
          };
          expect(
            jsonDecode(packageJsonFile.readAsStringSync()),
            equals({
              'name': 'existing_flutter',
              'scripts': {
                'release': 'custom-release',
                'release:dry': 'custom-release-dry',
              },
              'dependencies': {
                'semantic-release': '^24.0.0',
                'runtime-pkg': '^1.0.0',
              },
              'devDependencies': expectedDevDeps,
            }),
          );
          expect(
            infoLogs.join('\n'),
            contains(
              'package.json (added devDependencies: ${addedKeys.join(', ')})',
            ),
          );
          expect(infoLogs.join('\n'), contains('make npm-install'));

          infoLogs.clear();
          final rawAfterFirst = packageJsonFile.readAsStringSync();
          final secondResult = await runner.run([
            'init',
            'flutter_app',
            '-o',
            tempDir.path,
            '--force',
          ]);
          expect(secondResult, equals(ExitCode.success.code));
          expect(packageJsonFile.readAsStringSync(), equals(rawAfterFirst));
          expect(infoLogs.join('\n'), contains('package.json (unchanged)'));
          expect(infoLogs.join('\n'), isNot(contains('make npm-install')));
        },
      );

      test(
        'does not rewrite an already complete package.json',
        () async {
          // Intentionally compact JSON to verify the file is not rewritten.
          final devDeps = Map<String, String>.from(
            packageJsonReleaseDevDependencies,
          )..remove('semantic-release');
          final originalContent = jsonEncode({
            'name': 'app',
            'scripts': {'release': 'custom', 'release:dry': 'custom-dry'},
            'dependencies': {'semantic-release': '^24.0.0'},
            'devDependencies': devDeps,
          });
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync(originalContent);

          final result = await runner.run([
            'init',
            'flutter_app',
            '-o',
            tempDir.path,
          ]);

          expect(result, equals(ExitCode.success.code));
          expect(packageJsonFile.readAsStringSync(), equals(originalContent));
          expect(infoLogs.join('\n'), contains('package.json (unchanged)'));
          expect(infoLogs.join('\n'), isNot(contains('make npm-install')));
        },
      );

      for (final invalidCase in [
        (label: 'invalid JSON', content: '{invalid'),
        (label: 'non-object root', content: '["not", "an", "object"]'),
        (label: 'non-object scripts array', content: '{"scripts": ["a"]}'),
        (label: 'null scripts', content: '{"scripts": null}'),
        (
          label: 'non-object devDependencies array',
          content: '{"devDependencies": ["a"]}',
        ),
        (
          label: 'null devDependencies',
          content: '{"devDependencies": null}',
        ),
      ]) {
        test(
          'rejects ${invalidCase.label} in package.json before any write',
          () async {
            final packageJsonFile = File(
              path.join(tempDir.path, 'package.json'),
            )..writeAsStringSync(invalidCase.content);
            final makefileFile = File(path.join(tempDir.path, 'Makefile'));
            final releasercFile = File(
              path.join(tempDir.path, '.releaserc.json'),
            );
            final updateVersionFile = File(
              path.join(tempDir.path, 'scripts', 'update_version.sh'),
            );

            final result = await runner.run([
              'init',
              'flutter_app',
              '-o',
              tempDir.path,
            ]);

            expect(result, equals(ExitCode.data.code));
            expect(makefileFile.existsSync(), isFalse);
            expect(releasercFile.existsSync(), isFalse);
            expect(updateVersionFile.existsSync(), isFalse);
            expect(
              packageJsonFile.readAsStringSync(),
              equals(invalidCase.content),
            );
            verify(
              () => logger.err(any(that: contains('package.json'))),
            ).called(1);

            // Même avec --force, aucun fichier existant ne doit être écrasé.
            makefileFile.writeAsStringSync('original makefile');
            releasercFile.writeAsStringSync('original releaserc');
            final resultWithForce = await runner.run([
              'init',
              'flutter_app',
              '-o',
              tempDir.path,
              '--force',
            ]);

            expect(resultWithForce, equals(ExitCode.data.code));
            expect(
              makefileFile.readAsStringSync(),
              equals('original makefile'),
            );
            expect(
              releasercFile.readAsStringSync(),
              equals('original releaserc'),
            );
            expect(
              packageJsonFile.readAsStringSync(),
              equals(invalidCase.content),
            );
          },
        );
      }

      for (final protectedCase in [
        (label: 'Makefile', relativePath: ['Makefile']),
        (
          label: 'update_version.sh',
          relativePath: ['scripts', 'update_version.sh'],
        ),
      ]) {
        test(
          'fails on ${protectedCase.label} collision without --force',
          () async {
            final protectedFile =
                File(
                    path.joinAll([tempDir.path, ...protectedCase.relativePath]),
                  )
                  ..parent.createSync(recursive: true)
                  ..writeAsStringSync('existing');

            final result = await runner.run([
              'init',
              'flutter_app',
              '-o',
              tempDir.path,
            ]);

            expect(result, equals(ExitCode.usage.code));
            verify(
              () => logger.err(
                '${protectedCase.label} already exists at '
                '${protectedFile.path}. Use --force to overwrite.',
              ),
            ).called(1);
            expect(protectedFile.readAsStringSync(), equals('existing'));
            expect(
              File(path.join(tempDir.path, 'package.json')).existsSync(),
              isFalse,
            );
          },
        );
      }

      test('creates output directory when it does not exist', () async {
        final nestedDir = path.join(tempDir.path, 'nested', 'flutter');

        final result = await runner.run([
          'init',
          'flutter_app',
          '-o',
          nestedDir,
        ]);

        expect(result, equals(ExitCode.success.code));
        expect(File(path.join(nestedDir, 'Makefile')).existsSync(), isTrue);
      });

      test('returns software error when file creation fails', () async {
        final blocker = File(path.join(tempDir.path, 'blocker'))
          ..writeAsStringSync('not a directory');

        final result = await runner.run([
          'init',
          'flutter_app',
          '-o',
          blocker.path,
        ]);

        expect(result, equals(ExitCode.software.code));
        verify(
          () => logger.err(any(that: contains('Failed to create files:'))),
        ).called(1);
      });
    });

    group('init dart_cli', () {
      test(
        'generates Makefile, package.json, .releaserc.json and '
        'scripts/update_version.sh with default entrypoint bin/app.dart '
        'when package.json is absent',
        () async {
          final result = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
          ]);

          expect(result, equals(ExitCode.success.code));

          final entries = tempDir.listSync().map((e) => path.basename(e.path));
          expect(
            entries,
            unorderedEquals([
              'Makefile',
              'package.json',
              '.releaserc.json',
              'scripts',
            ]),
          );

          final releasercFile = File(
            path.join(tempDir.path, '.releaserc.json'),
          );
          final updateVersionFile = File(
            path.join(tempDir.path, 'scripts', 'update_version.sh'),
          );
          expect(releasercFile.existsSync(), isTrue);
          expect(updateVersionFile.existsSync(), isTrue);
          expect(
            releasercFile.readAsStringSync(),
            contains(r'./scripts/update_version.sh ${nextRelease.version}'),
          );
          expect(
            updateVersionFile.readAsStringSync(),
            contains('pubspec.yaml'),
          );
          if (Platform.isLinux || Platform.isMacOS) {
            final mode = updateVersionFile.statSync().mode;
            expect(mode & 0x49, isNonZero);
          }

          final packageJson =
              jsonDecode(
                    File(
                      path.join(tempDir.path, 'package.json'),
                    ).readAsStringSync(),
                  )
                  as Map<String, dynamic>;
          expect(packageJson['name'], equals('app'));
          expect(packageJson['version'], equals('1.0.0'));
          expect(packageJson['description'], equals('Dart CLI application'));
          expect(
            packageJson['scripts'],
            equals({
              'release': 'semantic-release --no-ci',
              'release:dry': 'semantic-release --dry-run --no-ci',
            }),
          );

          final makefile = File(
            path.join(tempDir.path, 'Makefile'),
          ).readAsStringSync();
          expect(makefile, contains('TARGET ?= bin/app.dart'));
          expect(makefile, contains('rm -rf .dart_tool build'));
          expect(makefile, contains(r'$(DART) test --coverage=coverage'));
          expect(
            makefile,
            contains(
              '.PHONY: help clean get upgrade run build-runner '
              'build-runner-watch test test-coverage npm-install release '
              'release-dry deploy-dry-run deploy',
            ),
          );
          expect(
            makefile,
            contains('  npm-install         Install npm dependencies'),
          );
          expect(
            makefile,
            contains('  release             Run semantic-release'),
          );
          expect(
            makefile,
            contains('  release-dry         Dry run semantic-release'),
          );
          expect(
            makefile,
            contains(
              '  deploy-dry-run      Validate package before publishing',
            ),
          );
          expect(
            makefile,
            contains('  deploy              Publish package to pub.dev'),
          );
          expect(makefile, contains('# RELEASE MANAGEMENT'));
          expect(makefile, contains('npm-install:\n\tnpm install'));
          expect(
            makefile,
            contains(
              'release:\n\t'
              r'GITHUB_TOKEN=$(shell gh auth token) npm run release',
            ),
          );
          expect(
            makefile,
            contains(
              'release-dry:\n\t'
              r'GITHUB_TOKEN=$(shell gh auth token) npm run release:dry',
            ),
          );
          expect(makefile, contains('# PACKAGE PUBLISHING'));
          expect(
            makefile,
            contains(
              'deploy-dry-run: ## Validate package before publishing\n\t'
              r'$(DART) pub publish --dry-run || [ $$? -eq 65 ]',
            ),
          );
          expect(
            makefile,
            contains(
              'deploy: ## Publish package to pub.dev\n\t'
              r'$(DART) pub publish',
            ),
          );
          expect(makefile, isNot(contains('genhtml')));
          expect(makefile, isNot(contains('open coverage')));
          expect(makefile, isNot(contains('build-apk:')));
          expect(makefile, isNot(contains('build-aab:')));
          expect(makefile, isNot(contains('build-ipa:')));
          expect(makefile, isNot(contains('upload-')));
          expect(makefile, isNot(contains('pod-install:')));
          expect(makefile, isNot(contains('icon-launcher:')));
          expect(makefile, isNot(contains('splash-screen:')));
          expect(makefile, isNot(contains('gen-assets:')));
          expect(makefile, isNot(contains('intl-utils:')));
          expect(makefile, isNot(contains('purge-unused-l10n:')));
          expect(makefile, isNot(contains('analyze:')));

          final definedTargets = RegExp(
            '^([a-z][a-z0-9-]*):',
            multiLine: true,
          ).allMatches(makefile).map((m) => m.group(1)!).toList();
          expect(
            definedTargets,
            equals([
              'help',
              'clean',
              'get',
              'upgrade',
              'run',
              'build-runner',
              'build-runner-watch',
              'test',
              'test-coverage',
              'npm-install',
              'release',
              'release-dry',
              'deploy-dry-run',
              'deploy',
            ]),
          );

          final firstStep = infoLogs.firstWhere((line) => line.contains('1. '));
          expect(firstStep, contains('make help'));
          expect(infoLogs.join('\n'), contains('.releaserc.json'));
          expect(infoLogs.join('\n'), contains('scripts/update_version.sh'));
          expect(infoLogs.join('\n'), contains('make npm-install'));
        },
      );

      test(
        'configures TARGET and package.json name with --app-name without '
        'creating Dart files',
        () async {
          final result = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
            '--app-name',
            'mon_outil',
          ]);

          expect(result, equals(ExitCode.success.code));
          final makefile = File(
            path.join(tempDir.path, 'Makefile'),
          ).readAsStringSync();
          expect(makefile, contains('TARGET ?= bin/mon_outil.dart'));
          final packageJson =
              jsonDecode(
                    File(
                      path.join(tempDir.path, 'package.json'),
                    ).readAsStringSync(),
                  )
                  as Map<String, dynamic>;
          expect(packageJson['name'], equals('mon_outil'));
          expect(packageJson['description'], equals('Dart CLI application'));
          expect(
            Directory(path.join(tempDir.path, 'bin')).existsSync(),
            isFalse,
          );
        },
      );

      for (final invalidName in [
        'my-tool',
        'MyTool',
        '123tool',
        '../evil',
        r'$(shell id)',
        'a; rm -rf /',
        '',
      ]) {
        test('rejects invalid Dart app name "$invalidName"', () async {
          final result = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
            '-n',
            invalidName,
          ]);

          expect(result, equals(ExitCode.usage.code));
          verify(
            () => logger.err(any(that: contains('Invalid Dart app name'))),
          ).called(1);
          expect(tempDir.listSync(), isEmpty);
        });
      }

      for (final protectedCase in [
        (label: 'Makefile', relativePath: ['Makefile']),
        (label: '.releaserc.json', relativePath: ['.releaserc.json']),
        (
          label: 'update_version.sh',
          relativePath: ['scripts', 'update_version.sh'],
        ),
      ]) {
        test(
          'fails on ${protectedCase.label} collision without --force',
          () async {
            final protectedFile =
                File(
                    path.joinAll([tempDir.path, ...protectedCase.relativePath]),
                  )
                  ..parent.createSync(recursive: true)
                  ..writeAsStringSync('existing');

            final result = await runner.run([
              'init',
              'dart_cli',
              '-o',
              tempDir.path,
            ]);

            expect(result, equals(ExitCode.usage.code));
            verify(
              () => logger.err(
                '${protectedCase.label} already exists at '
                '${protectedFile.path}. Use --force to overwrite.',
              ),
            ).called(1);
            expect(protectedFile.readAsStringSync(), equals('existing'));
            expect(
              File(path.join(tempDir.path, 'package.json')).existsSync(),
              isFalse,
            );
          },
        );
      }

      test(
        'adds missing scripts and devDependencies when package.json has '
        'neither and overwrites Makefile, .releaserc.json and '
        'update_version.sh with --force while preserving package.json',
        () async {
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync('{"name": "existing_cli", "keep": true}');

          final firstResult = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
            '-n',
            'mon_outil',
          ]);
          expect(firstResult, equals(ExitCode.success.code));
          final updated =
              jsonDecode(packageJsonFile.readAsStringSync())
                  as Map<String, dynamic>;
          expect(
            updated,
            equals({
              'name': 'existing_cli',
              'keep': true,
              'scripts': {
                'release': 'semantic-release --no-ci',
                'release:dry': 'semantic-release --dry-run --no-ci',
              },
              'devDependencies': packageJsonReleaseDevDependencies,
            }),
          );
          final releaserc = File(path.join(tempDir.path, '.releaserc.json'));
          final updateVersion = File(
            path.join(tempDir.path, 'scripts', 'update_version.sh'),
          );
          expect(releaserc.existsSync(), isTrue);
          expect(updateVersion.existsSync(), isTrue);
          expect(
            infoLogs.join('\n'),
            contains(
              'package.json (added scripts: release, release:dry; '
              'added devDependencies: '
              '${packageJsonReleaseDevDependencies.keys.join(', ')})',
            ),
          );
          expect(infoLogs.join('\n'), contains('make npm-install'));

          // Avec --force : Makefile, .releaserc.json et update_version.sh
          // sont remplacés, tandis que package.json reste intact.
          releaserc.writeAsStringSync('{"custom": true}');
          updateVersion.writeAsStringSync('# custom');
          infoLogs.clear();
          final rawAfterFirst = packageJsonFile.readAsStringSync();
          final secondResult = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
            '-n',
            'autre_outil',
            '--force',
          ]);
          expect(secondResult, equals(ExitCode.success.code));
          final makefile = File(
            path.join(tempDir.path, 'Makefile'),
          ).readAsStringSync();
          expect(makefile, contains('TARGET ?= bin/autre_outil.dart'));
          expect(packageJsonFile.readAsStringSync(), equals(rawAfterFirst));
          expect(infoLogs.join('\n'), contains('package.json (unchanged)'));
          expect(infoLogs.join('\n'), isNot(contains('make npm-install')));
          expect(
            releaserc.readAsStringSync(),
            isNot(equals('{"custom": true}')),
          );
          expect(
            updateVersion.readAsStringSync(),
            isNot(equals('# custom')),
          );
        },
      );

      test(
        'adds only missing script and devDependencies while preserving '
        'custom script even with --force',
        () async {
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync(
              jsonEncode({
                'name': 'my_cli',
                'private': true,
                'scripts': {
                  'release': 'custom-release --flag',
                  'lint': 'dart analyze',
                },
              }),
            );

          final firstResult = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
          ]);
          expect(firstResult, equals(ExitCode.success.code));
          expect(
            jsonDecode(packageJsonFile.readAsStringSync()),
            equals({
              'name': 'my_cli',
              'private': true,
              'scripts': {
                'release': 'custom-release --flag',
                'lint': 'dart analyze',
                'release:dry': 'semantic-release --dry-run --no-ci',
              },
              'devDependencies': packageJsonReleaseDevDependencies,
            }),
          );
          expect(
            infoLogs.join('\n'),
            contains(
              'package.json (added scripts: release:dry; '
              'added devDependencies: '
              '${packageJsonReleaseDevDependencies.keys.join(', ')})',
            ),
          );
          expect(infoLogs.join('\n'), contains('make npm-install'));

          final secondResult = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
            '-n',
            'renamed_cli',
            '--force',
          ]);
          expect(secondResult, equals(ExitCode.success.code));
          expect(
            jsonDecode(packageJsonFile.readAsStringSync()),
            equals({
              'name': 'my_cli',
              'private': true,
              'scripts': {
                'release': 'custom-release --flag',
                'lint': 'dart analyze',
                'release:dry': 'semantic-release --dry-run --no-ci',
              },
              'devDependencies': packageJsonReleaseDevDependencies,
            }),
          );
        },
      );

      test(
        'completes missing devDependencies when release scripts already exist '
        'without duplicating packages in dependencies and stays idempotent',
        () async {
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync(
              jsonEncode({
                'name': 'existing_cli',
                'scripts': {
                  'release': 'semantic-release --no-ci',
                  'release:dry': 'semantic-release --dry-run --no-ci',
                },
                'dependencies': {
                  'semantic-release': '^24.0.0',
                  'runtime-pkg': '^1.2.3',
                },
              }),
            );

          final firstResult = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
          ]);
          expect(firstResult, equals(ExitCode.success.code));

          final expectedDevDeps = Map<String, String>.from(
            packageJsonReleaseDevDependencies,
          )..remove('semantic-release');
          expect(
            jsonDecode(packageJsonFile.readAsStringSync()),
            equals({
              'name': 'existing_cli',
              'scripts': {
                'release': 'semantic-release --no-ci',
                'release:dry': 'semantic-release --dry-run --no-ci',
              },
              'dependencies': {
                'semantic-release': '^24.0.0',
                'runtime-pkg': '^1.2.3',
              },
              'devDependencies': expectedDevDeps,
            }),
          );
          expect(
            infoLogs.join('\n'),
            contains(
              'package.json (added devDependencies: '
              '${expectedDevDeps.keys.join(', ')})',
            ),
          );
          expect(infoLogs.join('\n'), contains('make npm-install'));

          infoLogs.clear();
          final rawAfterFirst = packageJsonFile.readAsStringSync();
          final secondResult = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
            '--force',
          ]);
          expect(secondResult, equals(ExitCode.success.code));
          expect(packageJsonFile.readAsStringSync(), equals(rawAfterFirst));
          expect(infoLogs.join('\n'), contains('package.json (unchanged)'));
          expect(infoLogs.join('\n'), isNot(contains('make npm-install')));
        },
      );

      test(
        'preserves custom devDependencies versions and unrelated packages',
        () async {
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync(
              jsonEncode({
                'name': 'existing_cli',
                'scripts': {
                  'release': 'custom-release',
                  'release:dry': 'custom-release-dry',
                },
                'devDependencies': {
                  'semantic-release': '^24.1.0',
                  'eslint': '^9.0.0',
                },
              }),
            );

          final result = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
          ]);
          expect(result, equals(ExitCode.success.code));

          final expectedDevDeps = {
            'semantic-release': '^24.1.0',
            'eslint': '^9.0.0',
            for (final entry in packageJsonReleaseDevDependencies.entries)
              if (entry.key != 'semantic-release') entry.key: entry.value,
          };
          expect(
            jsonDecode(packageJsonFile.readAsStringSync()),
            equals({
              'name': 'existing_cli',
              'scripts': {
                'release': 'custom-release',
                'release:dry': 'custom-release-dry',
              },
              'devDependencies': expectedDevDeps,
            }),
          );
          expect(infoLogs.join('\n'), contains('make npm-install'));
        },
      );

      test(
        'does not rewrite an already complete package.json',
        () async {
          // Format compact volontaire pour vérifier l'absence de réécriture.
          final devDeps = Map<String, String>.from(
            packageJsonReleaseDevDependencies,
          )..remove('semantic-release');
          final originalContent = jsonEncode({
            'name': 'cli',
            'scripts': {'release': 'custom', 'release:dry': 'custom-dry'},
            'dependencies': {'semantic-release': '^24.0.0'},
            'devDependencies': devDeps,
          });
          final packageJsonFile = File(path.join(tempDir.path, 'package.json'))
            ..writeAsStringSync(originalContent);

          final result = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
          ]);

          expect(result, equals(ExitCode.success.code));
          expect(packageJsonFile.readAsStringSync(), equals(originalContent));
          expect(infoLogs.join('\n'), contains('package.json (unchanged)'));
          expect(infoLogs.join('\n'), isNot(contains('make npm-install')));
        },
      );

      for (final invalidCase in [
        (label: 'invalid JSON', content: '{invalid'),
        (label: 'non-object root', content: '["not", "an", "object"]'),
        (label: 'non-object scripts array', content: '{"scripts": ["a"]}'),
        (label: 'null scripts', content: '{"scripts": null}'),
        (
          label: 'non-object devDependencies array',
          content: '{"devDependencies": ["a"]}',
        ),
        (
          label: 'null devDependencies',
          content: '{"devDependencies": null}',
        ),
      ]) {
        test(
          'rejects ${invalidCase.label} in package.json before any write',
          () async {
            final packageJsonFile = File(
              path.join(tempDir.path, 'package.json'),
            )..writeAsStringSync(invalidCase.content);
            final makefileFile = File(path.join(tempDir.path, 'Makefile'));
            final releasercFile = File(
              path.join(tempDir.path, '.releaserc.json'),
            );
            final updateVersionFile = File(
              path.join(tempDir.path, 'scripts', 'update_version.sh'),
            );

            final resultWithoutMakefile = await runner.run([
              'init',
              'dart_cli',
              '-o',
              tempDir.path,
            ]);

            expect(resultWithoutMakefile, equals(ExitCode.data.code));
            expect(makefileFile.existsSync(), isFalse);
            expect(releasercFile.existsSync(), isFalse);
            expect(updateVersionFile.existsSync(), isFalse);
            expect(
              packageJsonFile.readAsStringSync(),
              equals(invalidCase.content),
            );
            verify(
              () => logger.err(any(that: contains('package.json'))),
            ).called(1);

            // Même avec --force, aucun fichier existant ne doit être écrasé.
            makefileFile.writeAsStringSync('original makefile');
            releasercFile.writeAsStringSync('original releaserc');
            updateVersionFile
              ..parent.createSync(recursive: true)
              ..writeAsStringSync('original script');
            final resultWithForce = await runner.run([
              'init',
              'dart_cli',
              '-o',
              tempDir.path,
              '--force',
            ]);

            expect(resultWithForce, equals(ExitCode.data.code));
            expect(
              makefileFile.readAsStringSync(),
              equals('original makefile'),
            );
            expect(
              releasercFile.readAsStringSync(),
              equals('original releaserc'),
            );
            expect(
              updateVersionFile.readAsStringSync(),
              equals('original script'),
            );
            expect(
              packageJsonFile.readAsStringSync(),
              equals(invalidCase.content),
            );
          },
        );
      }

      test('creates output directory when it does not exist', () async {
        final nestedDir = path.join(tempDir.path, 'nested', 'cli');

        final result = await runner.run(['init', 'dart_cli', '-o', nestedDir]);

        expect(result, equals(ExitCode.success.code));
        expect(File(path.join(nestedDir, 'Makefile')).existsSync(), isTrue);
      });

      test('returns software error when file creation fails', () async {
        final blocker = File(path.join(tempDir.path, 'blocker'))
          ..writeAsStringSync('not a directory');

        final result = await runner.run([
          'init',
          'dart_cli',
          '-o',
          blocker.path,
        ]);

        expect(result, equals(ExitCode.software.code));
        verify(
          () => logger.err(any(that: contains('Failed to create files:'))),
        ).called(1);
      });
    });

    group('make installation warning', () {
      for (final entry in {
        'macos': 'xcode-select --install',
        'linux': 'sudo apt-get install build-essential',
        'windows': 'choco install make',
        'fuchsia': 'Please install make using your system package manager',
      }.entries) {
        test(
          'warns with ${entry.key} instructions when make is missing',
          () async {
            final warnLogs = <String>[];
            when(() => logger.warn(any())).thenAnswer((invocation) {
              final message = invocation.positionalArguments.first as String?;
              if (message != null) warnLogs.add(message);
            });

            final commandRunner = CommandRunner<int>('test', 'test')
              ..addCommand(
                InitDartCliCommand(
                  logger: logger,
                  operatingSystem: entry.key,
                  runProcess: (executable, _) async {
                    if (executable == 'make' && entry.key == 'macos') {
                      throw const ProcessException('make', ['--version']);
                    }
                    if (executable == 'make') {
                      return ProcessResult(0, 1, '', 'not found');
                    }
                    return ProcessResult(0, 0, '', '');
                  },
                ),
              );

            final result = await commandRunner.run([
              'dart_cli',
              '-o',
              tempDir.path,
            ]);

            expect(result, equals(ExitCode.success.code));
            expect(warnLogs.join('\n'), contains(entry.value));
          },
        );
      }
    });
  });
}
