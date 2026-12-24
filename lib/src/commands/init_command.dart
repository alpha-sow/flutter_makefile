import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:flutter_makefile/src/init/dart_cli_makefile_template.dart';
import 'package:flutter_makefile/src/init/makefile_template.dart';
import 'package:flutter_makefile/src/init/package_json_template.dart';
import 'package:flutter_makefile/src/init/releaserc_template.dart';
import 'package:flutter_makefile/src/init/update_version_template.dart';
import 'package:mason_logger/mason_logger.dart';
import 'package:path/path.dart' as path;

/// {@template init_command}
///
/// `flutter_makefile init <subcommand>`
/// Commande parente d'initialisation d'un Makefile selon le profil choisi.
/// {@endtemplate}
class InitCommand extends Command<int> {
  /// {@macro init_command}
  InitCommand({required this._logger}) {
    addSubcommand(InitFlutterAppCommand(logger: _logger));
    addSubcommand(InitDartCliCommand(logger: _logger));
  }

  @override
  String get description =>
      'Initialize a project with a Makefile (flutter_app or dart_cli)';

  @override
  String get name => 'init';

  final Logger _logger;

  @override
  void printUsage() => _logger.info(usage);
}

abstract class _InitProfileCommand extends Command<int> {
  _InitProfileCommand({
    required this._logger,
    required String appNameHelp,
    Future<ProcessResult> Function(String, List<String>)? runProcess,
    String? operatingSystem,
  }) : _runProcess = runProcess ?? Process.run,
       _operatingSystem = operatingSystem ?? Platform.operatingSystem {
    argParser
      ..addOption(
        'output',
        abbr: 'o',
        help: 'Output directory for the files',
        defaultsTo: '.',
      )
      ..addOption(
        'app-name',
        abbr: 'n',
        help: appNameHelp,
        defaultsTo: 'app',
      )
      ..addFlag(
        'force',
        abbr: 'f',
        help: 'Overwrite existing files if they exist',
        negatable: false,
      );
  }

  final Logger _logger;
  final Future<ProcessResult> Function(String, List<String>) _runProcess;
  final String _operatingSystem;

  String get outputDir => argResults?['output'] as String? ?? '.';
  String get appName => argResults?['app-name'] as String? ?? 'app';
  bool get force => argResults?['force'] as bool? ?? false;

  @override
  void printUsage() => _logger.info(usage);

  /// Vérifie les collisions avant toute écriture sur les fichiers du profil.
  bool _hasCollision(List<({String label, File file})> files) {
    if (force) return false;
    for (final entry in files) {
      if (entry.file.existsSync()) {
        _logger.err(
          '${entry.label} already exists at ${entry.file.path}. '
          'Use --force to overwrite.',
        );
        return true;
      }
    }
    return false;
  }

  /// Vérifie si make est installé sur le système.
  Future<void> _checkMakeInstallation() async {
    try {
      final result = await _runProcess('make', ['--version']);
      if (result.exitCode == 0) {
        _logger.detail('make is installed');
        return;
      }
    } on Exception catch (_) {
      // make n'est pas installé
    }

    _logger
      ..warn('')
      ..warn('${lightYellow.wrap('⚠')} make is not installed on your system')
      ..warn('')
      ..warn('${styleBold.wrap('Installation instructions:')}');

    switch (_operatingSystem) {
      case 'macos':
        _logger
          ..warn('  macOS: Install Xcode Command Line Tools')
          ..warn('  ${lightCyan.wrap('xcode-select --install')}')
          ..warn('')
          ..warn('  Or install via Homebrew:')
          ..warn('  ${lightCyan.wrap('brew install make')}');
      case 'linux':
        _logger
          ..warn('  Ubuntu/Debian:')
          ..warn('  ${lightCyan.wrap('sudo apt-get install build-essential')}')
          ..warn('')
          ..warn('  Fedora/RHEL:')
          ..warn('  ${lightCyan.wrap('sudo dnf install make')}')
          ..warn('')
          ..warn('  Arch Linux:')
          ..warn('  ${lightCyan.wrap('sudo pacman -S make')}');
      case 'windows':
        _logger
          ..warn('  Windows: Install via Chocolatey')
          ..warn('  ${lightCyan.wrap('choco install make')}')
          ..warn('')
          ..warn('  Or install via Scoop:')
          ..warn('  ${lightCyan.wrap('scoop install make')}')
          ..warn('')
          ..warn('  Or use WSL (Windows Subsystem for Linux)');
      default:
        _logger.warn('  Please install make using your system package manager');
    }

    _logger.warn('');
  }

  /// Prépare `package.json` avant toute écriture disque afin de rejeter un
  /// manifeste invalide sans modifier le projet.
  ({
    String? content,
    String summary,
    bool created,
    bool addedDependencies,
    String? error,
  })
  _preparePackageJson(File packageJsonFile, {required String appDescription}) {
    if (!packageJsonFile.existsSync()) {
      final content = packageJsonTemplate
          .replaceAll('{{APP_NAME}}', appName)
          .replaceAll('{{APP_VERSION}}', '1.0.0')
          .replaceAll('{{APP_DESCRIPTION}}', appDescription);
      return (
        content: content,
        summary: 'package.json',
        created: true,
        addedDependencies: false,
        error: null,
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(packageJsonFile.readAsStringSync());
    } on FormatException catch (e) {
      return (
        content: null,
        summary: 'package.json',
        created: false,
        addedDependencies: false,
        error: 'Invalid JSON in ${packageJsonFile.path}: ${e.message}',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return (
        content: null,
        summary: 'package.json',
        created: false,
        addedDependencies: false,
        error: 'Invalid ${packageJsonFile.path}: root must be a JSON object.',
      );
    }

    final Map<String, dynamic> scripts;
    if (!decoded.containsKey('scripts')) {
      scripts = <String, dynamic>{};
      decoded['scripts'] = scripts;
    } else {
      final rawScripts = decoded['scripts'];
      if (rawScripts is! Map<String, dynamic>) {
        return (
          content: null,
          summary: 'package.json',
          created: false,
          addedDependencies: false,
          error:
              'Invalid ${packageJsonFile.path}: '
              '"scripts" must be a JSON object.',
        );
      }
      scripts = rawScripts;
    }

    final addedScripts = <String>[];
    for (final entry in packageJsonReleaseScripts.entries) {
      if (!scripts.containsKey(entry.key)) {
        scripts[entry.key] = entry.value;
        addedScripts.add(entry.key);
      }
    }

    final addedDevDependencies = <String>[];
    final hasDevDependenciesKey = decoded.containsKey('devDependencies');
    final Map<String, dynamic> devDependencies;
    if (!hasDevDependenciesKey) {
      devDependencies = <String, dynamic>{};
    } else {
      final rawDevDependencies = decoded['devDependencies'];
      if (rawDevDependencies is! Map<String, dynamic>) {
        return (
          content: null,
          summary: 'package.json',
          created: false,
          addedDependencies: false,
          error:
              'Invalid ${packageJsonFile.path}: '
              '"devDependencies" must be a JSON object.',
        );
      }
      devDependencies = rawDevDependencies;
    }

    final rawDependencies = decoded['dependencies'];
    final dependencies = rawDependencies is Map<String, dynamic>
        ? rawDependencies
        : const <String, dynamic>{};

    for (final entry in packageJsonReleaseDevDependencies.entries) {
      if (!devDependencies.containsKey(entry.key) &&
          !dependencies.containsKey(entry.key)) {
        devDependencies[entry.key] = entry.value;
        addedDevDependencies.add(entry.key);
      }
    }

    if (!hasDevDependenciesKey && addedDevDependencies.isNotEmpty) {
      decoded['devDependencies'] = devDependencies;
    }

    final changes = <String>[
      if (addedScripts.isNotEmpty) 'added scripts: ${addedScripts.join(', ')}',
      if (addedDevDependencies.isNotEmpty)
        'added devDependencies: ${addedDevDependencies.join(', ')}',
    ];

    if (changes.isEmpty) {
      return (
        content: null,
        summary: 'package.json (unchanged)',
        created: false,
        addedDependencies: false,
        error: null,
      );
    }

    final encoded = '${const JsonEncoder.withIndent('  ').convert(decoded)}\n';
    return (
      content: encoded,
      summary: 'package.json (${changes.join('; ')})',
      created: false,
      addedDependencies: addedDevDependencies.isNotEmpty,
      error: null,
    );
  }
}

/// {@template init_flutter_app_command}
///
/// `flutter_makefile init flutter_app`
/// Initialise un projet Flutter avec Makefile et configuration de release.
/// {@endtemplate}
class InitFlutterAppCommand extends _InitProfileCommand {
  /// {@macro init_flutter_app_command}
  InitFlutterAppCommand({
    required super.logger,
    super.runProcess,
    super.operatingSystem,
  }) : super(appNameHelp: 'App name for package.json');

  @override
  String get name => 'flutter_app';

  @override
  String get description =>
      'Initialize a Flutter app project with Makefile and release config';

  @override
  Future<int> run() async {
    await _checkMakeInstallation();

    final makefilePath = path.join(outputDir, 'Makefile');
    final packageJsonPath = path.join(outputDir, 'package.json');
    final releasercPath = path.join(outputDir, '.releaserc.json');
    final scriptsDir = path.join(outputDir, 'scripts');
    final updateVersionPath = path.join(scriptsDir, 'update_version.sh');

    final makefileFile = File(makefilePath);
    final packageJsonFile = File(packageJsonPath);
    final releasercFile = File(releasercPath);
    final updateVersionFile = File(updateVersionPath);

    if (_hasCollision([
      (label: 'Makefile', file: makefileFile),
      (label: '.releaserc.json', file: releasercFile),
      (label: 'update_version.sh', file: updateVersionFile),
    ])) {
      return ExitCode.usage.code;
    }

    try {
      final packageJsonPlan = _preparePackageJson(
        packageJsonFile,
        appDescription: 'Flutter mobile application',
      );
      if (packageJsonPlan.error != null) {
        _logger.err(packageJsonPlan.error);
        return ExitCode.data.code;
      }

      final dir = Directory(outputDir);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }

      final scriptsDirectory = Directory(scriptsDir);
      if (!scriptsDirectory.existsSync()) {
        scriptsDirectory.createSync(recursive: true);
      }

      final progress = _logger.progress('Generating files');

      makefileFile.writeAsStringSync(makefileTemplate);

      if (packageJsonPlan.content case final packageJsonContent?) {
        packageJsonFile.writeAsStringSync(packageJsonContent);
      }

      releasercFile.writeAsStringSync(releasercTemplate);

      updateVersionFile.writeAsStringSync(updateVersionTemplate);
      if (_operatingSystem == 'linux' || _operatingSystem == 'macos') {
        await _runProcess('chmod', ['+x', updateVersionPath]);
      }

      await Future<void>.delayed(const Duration(milliseconds: 500));
      progress.complete('Generated project files');

      final nextSteps = [
        'Run ${lightCyan.wrap('make help')} to list available commands',
        if (packageJsonPlan.created || packageJsonPlan.addedDependencies)
          'Install npm dependencies: ${lightCyan.wrap('make npm-install')}',
        'Customize the configuration variables in the Makefile',
        'Update repository URL in package.json',
        'Run ${lightCyan.wrap('make run')} to test your app',
        'Run ${lightCyan.wrap('make build-apk')} to build your app',
        'Use ${lightCyan.wrap('make release')} for automated versioning',
      ];

      _logger
        ..info('')
        ..success('${lightGreen.wrap('✓')} Files created successfully!')
        ..info('')
        ..info('${styleBold.wrap('Generated files:')}')
        ..info('  ${lightCyan.wrap('✓')} Makefile')
        ..info('  ${lightCyan.wrap('✓')} ${packageJsonPlan.summary}')
        ..info('  ${lightCyan.wrap('✓')} .releaserc.json')
        ..info('  ${lightCyan.wrap('✓')} scripts/update_version.sh')
        ..info('')
        ..info('${styleBold.wrap('Next steps:')}');

      for (var i = 0; i < nextSteps.length; i++) {
        _logger.info('  ${i + 1}. ${nextSteps[i]}');
      }

      _logger.info('');

      return ExitCode.success.code;
    } on Exception catch (e) {
      _logger.err('Failed to create files: $e');
      return ExitCode.software.code;
    }
  }
}

/// {@template init_dart_cli_command}
///
/// `flutter_makefile init dart_cli`
/// Initialise un projet Dart CLI avec un Makefile dédié.
/// {@endtemplate}
class InitDartCliCommand extends _InitProfileCommand {
  /// {@macro init_dart_cli_command}
  InitDartCliCommand({
    required super.logger,
    super.runProcess,
    super.operatingSystem,
  }) : super(
         appNameHelp: 'Dart package/entrypoint name for bin/<app-name>.dart',
       );

  // Nom de package/point d'entrée Dart valide sans métacaractères Make/shell.
  static final _dartNamePattern = RegExp(r'^[a-z][a-z0-9_]*$');

  @override
  String get name => 'dart_cli';

  @override
  String get description =>
      'Initialize a Dart CLI project with Makefile and release config';

  @override
  Future<int> run() async {
    if (!_dartNamePattern.hasMatch(appName)) {
      _logger.err(
        'Invalid Dart app name "$appName". '
        'Use lowercase letters, digits, and underscores, starting with a '
        'letter (e.g. "my_tool").',
      );
      return ExitCode.usage.code;
    }

    await _checkMakeInstallation();

    final makefilePath = path.join(outputDir, 'Makefile');
    final packageJsonPath = path.join(outputDir, 'package.json');
    final releasercPath = path.join(outputDir, '.releaserc.json');
    final scriptsDir = path.join(outputDir, 'scripts');
    final updateVersionPath = path.join(scriptsDir, 'update_version.sh');

    final makefileFile = File(makefilePath);
    final packageJsonFile = File(packageJsonPath);
    final releasercFile = File(releasercPath);
    final updateVersionFile = File(updateVersionPath);

    if (_hasCollision([
      (label: 'Makefile', file: makefileFile),
      (label: '.releaserc.json', file: releasercFile),
      (label: 'update_version.sh', file: updateVersionFile),
    ])) {
      return ExitCode.usage.code;
    }

    try {
      final packageJsonPlan = _preparePackageJson(
        packageJsonFile,
        appDescription: 'Dart CLI application',
      );
      if (packageJsonPlan.error != null) {
        _logger.err(packageJsonPlan.error);
        return ExitCode.data.code;
      }

      final dir = Directory(outputDir);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }

      final scriptsDirectory = Directory(scriptsDir);
      if (!scriptsDirectory.existsSync()) {
        scriptsDirectory.createSync(recursive: true);
      }

      final progress = _logger.progress('Generating files');

      final makefileContent = dartCliMakefileTemplate.replaceAll(
        '{{APP_NAME}}',
        appName,
      );
      makefileFile.writeAsStringSync(makefileContent);

      if (packageJsonPlan.content case final packageJsonContent?) {
        packageJsonFile.writeAsStringSync(packageJsonContent);
      }

      releasercFile.writeAsStringSync(releasercTemplate);

      updateVersionFile.writeAsStringSync(updateVersionTemplate);
      if (_operatingSystem == 'linux' || _operatingSystem == 'macos') {
        await _runProcess('chmod', ['+x', updateVersionPath]);
      }

      await Future<void>.delayed(const Duration(milliseconds: 500));
      progress.complete('Generated project files');

      _logger
        ..info('')
        ..success('${lightGreen.wrap('✓')} Files created successfully!')
        ..info('')
        ..info('${styleBold.wrap('Generated files:')}')
        ..info('  ${lightCyan.wrap('✓')} Makefile')
        ..info('  ${lightCyan.wrap('✓')} ${packageJsonPlan.summary}')
        ..info('  ${lightCyan.wrap('✓')} .releaserc.json')
        ..info('  ${lightCyan.wrap('✓')} scripts/update_version.sh')
        ..info('')
        ..info('${styleBold.wrap('Next steps:')}')
        ..info(
          '  1. Run ${lightCyan.wrap('make help')} to list available commands',
        )
        ..info(
          '  2. Run ${lightCyan.wrap('make get')} to fetch Dart dependencies',
        )
        ..info(
          '  3. Run ${lightCyan.wrap('make run')} to execute '
          'bin/$appName.dart',
        )
        ..info('  4. Run ${lightCyan.wrap('make test')} to run your tests');

      if (packageJsonPlan.created || packageJsonPlan.addedDependencies) {
        _logger.info(
          '  5. Run ${lightCyan.wrap('make npm-install')} to install '
          'semantic-release dependencies',
        );
      }

      _logger.info('');

      return ExitCode.success.code;
    } on Exception catch (e) {
      _logger.err('Failed to create files: $e');
      return ExitCode.software.code;
    }
  }
}
