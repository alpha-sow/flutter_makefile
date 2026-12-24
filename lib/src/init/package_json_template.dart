import 'dart:convert';

/// Scripts npm requis pour semantic-release.
const packageJsonReleaseScript = 'semantic-release --no-ci';
const packageJsonReleaseDryScript = 'semantic-release --dry-run --no-ci';

const packageJsonReleaseScripts = <String, String>{
  'release': packageJsonReleaseScript,
  'release:dry': packageJsonReleaseDryScript,
};

/// Development dependencies required for semantic-release.
const packageJsonReleaseDevDependencies = <String, String>{
  '@semantic-release/changelog': '^6.0.3',
  '@semantic-release/commit-analyzer': '^11.1.0',
  '@semantic-release/exec': '^6.0.3',
  '@semantic-release/git': '^10.0.1',
  '@semantic-release/github': '^9.2.6',
  '@semantic-release/release-notes-generator': '^12.1.0',
  'conventional-changelog-cli': '^5.0.0',
  'semantic-release': '^23.1.1',
};

/// The package.json template for projects using semantic-release
final packageJsonTemplate =
    '${const JsonEncoder.withIndent('  ').convert(<String, Object>{
      'name': '{{APP_NAME}}',
      'version': '{{APP_VERSION}}',
      'description': '{{APP_DESCRIPTION}}',
      'private': true,
      'scripts': packageJsonReleaseScripts,
      'devDependencies': packageJsonReleaseDevDependencies,
    })}\n';
