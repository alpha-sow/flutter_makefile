import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:flutter_makefile/src/command_runner.dart';
import 'package:flutter_makefile/src/commands/init_command.dart';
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

          final firstStep = infoLogs.firstWhere((line) => line.contains('1. '));
          expect(firstStep, contains('make help'));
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

      test('overwrites all 4 files with --force', () async {
        final makefileFile = File(path.join(tempDir.path, 'Makefile'))
          ..writeAsStringSync('old');

        final result = await runner.run([
          'init',
          'flutter_app',
          '-o',
          tempDir.path,
          '-f',
        ]);

        expect(result, equals(ExitCode.success.code));
        expect(makefileFile.readAsStringSync(), contains('FLUTTER ?= flutter'));
      });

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
        'generates only Makefile with default entrypoint bin/app.dart',
        () async {
          final result = await runner.run([
            'init',
            'dart_cli',
            '-o',
            tempDir.path,
          ]);

          expect(result, equals(ExitCode.success.code));

          final entries = tempDir.listSync().map((e) => path.basename(e.path));
          expect(entries, equals(['Makefile']));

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
        },
      );

      test(
        'configures TARGET with --app-name without creating Dart files',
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

      test('fails when Makefile exists without --force', () async {
        final makefileFile = File(path.join(tempDir.path, 'Makefile'))
          ..writeAsStringSync('custom makefile');

        final result = await runner.run([
          'init',
          'dart_cli',
          '-o',
          tempDir.path,
        ]);

        expect(result, equals(ExitCode.usage.code));
        verify(
          () => logger.err(
            'Makefile already exists at ${makefileFile.path}. '
            'Use --force to overwrite.',
          ),
        ).called(1);
        expect(makefileFile.readAsStringSync(), equals('custom makefile'));
      });

      test('ignores and preserves existing release files with and without '
          '--force', () async {
        final packageJson = File(path.join(tempDir.path, 'package.json'))
          ..writeAsStringSync('{"keep": true}');
        final releaserc = File(path.join(tempDir.path, '.releaserc.json'))
          ..writeAsStringSync('{"keep": true}');
        final scriptsDir = Directory(path.join(tempDir.path, 'scripts'))
          ..createSync(recursive: true);
        final updateVersion = File(
          path.join(scriptsDir.path, 'update_version.sh'),
        )..writeAsStringSync('# keep');

        // Sans --force : aucune collision avec les fichiers de release.
        final firstResult = await runner.run([
          'init',
          'dart_cli',
          '-o',
          tempDir.path,
          '-n',
          'mon_outil',
        ]);
        expect(firstResult, equals(ExitCode.success.code));
        expect(packageJson.readAsStringSync(), equals('{"keep": true}'));
        expect(releaserc.readAsStringSync(), equals('{"keep": true}'));
        expect(updateVersion.readAsStringSync(), equals('# keep'));

        // Avec --force : seul Makefile est remplacé, les fichiers de release
        // restent intacts.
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
        expect(packageJson.readAsStringSync(), equals('{"keep": true}'));
        expect(releaserc.readAsStringSync(), equals('{"keep": true}'));
        expect(updateVersion.readAsStringSync(), equals('# keep'));
      });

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
                  runProcess: (_, _) async {
                    if (entry.key == 'macos') {
                      throw const ProcessException('make', ['--version']);
                    }
                    return ProcessResult(0, 1, '', 'not found');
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
