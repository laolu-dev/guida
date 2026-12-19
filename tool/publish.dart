// Checks the campus content and publishes it to Firestore.
//
//   dart run tool/publish.dart                       check only, no connection
//   dart run tool/publish.dart --to guida-a3f67      show changes, ask, publish
//
// Publishing uses your own Google sign-in, through the Google Cloud CLI.
// With FIRESTORE_EMULATOR_HOST set, it publishes to the emulator instead.
import 'dart:convert';
import 'dart:io';

import 'package:guida/domain/catalogue_parser.dart';

import 'src/firestore_client.dart';
import 'src/publishing.dart';

const _usage =
    'Use: dart run tool/publish.dart [--to <project>] [--content <file>]';

Future<void> main(List<String> arguments) async {
  final (:project, :path) = switch (arguments) {
    [] => (project: null, path: _content),
    ['--to', final to] => (project: to, path: _content),
    ['--content', final file] => (project: null, path: file),
    ['--to', final to, '--content', final file] => (project: to, path: file),
    _ => (project: '', path: ''),
  };
  if (project == '') {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  try {
    final content = _read(path);
    if (project != null) await _publish(content, project);
  } on CatalogueFormatException catch (error) {
    _fail('$error');
  } on PublishRefused catch (error) {
    _fail('$error');
  } on FirestoreException catch (error) {
    _fail('$error');
  } on IOException catch (error) {
    _fail('Could not finish: $error');
  }
}

const _content = 'content/catalogue.json';

void _fail(String message) {
  stderr.writeln(message);
  exitCode = 1;
}

Json _read(String path) {
  final Object? json;
  try {
    json = jsonDecode(File(path).readAsStringSync());
  } on FormatException catch (error) {
    throw PublishRefused('$path is not valid JSON: ${error.message}');
  }
  final catalogue = CatalogueParser().parse(json);
  final photos = [
    for (final place in catalogue.places) ...[
      ?place.photo,
      for (final route in place.routes)
        for (final step in route.steps) ?step.photo,
    ],
  ];
  final missing = photos.where((photo) => !File(photo).existsSync());
  if (missing.isNotEmpty) {
    throw PublishRefused('Photos not found: ${missing.join(', ')}');
  }
  documentsFor(json! as Json);
  final routes = catalogue.places.where((place) => place.routes.isNotEmpty);
  stdout.writeln(
    'Version ${catalogue.version} is valid: ${catalogue.places.length} places, '
    '${routes.length} with directions.',
  );
  return json as Json;
}

Future<void> _publish(Json content, String project) async {
  final emulator = Platform.environment['FIRESTORE_EMULATOR_HOST'];
  // "demo-" projects exist only in the emulator, so neither can reach the other.
  if (project.startsWith('demo-') != (emulator != null)) {
    throw const PublishRefused(
      'Use a "demo-" project with the emulator, and only there.',
    );
  }
  final client = FirestoreClient(
    project: project,
    token: emulator != null ? 'owner' : _signIn(),
    emulator: emulator,
  );
  try {
    final plan = await PublishPlan.make(content, client);
    stdout.writeln(
      '\n$project: ${plan.from == null ? 'first publish' : 'version ${plan.from}'}'
      ' -> version ${plan.to}',
    );
    _show('New', plan.added);
    _show('Changed', plan.changed);
    _show('Removed', plan.removed);
    if (plan.removed.isNotEmpty) {
      stdout.writeln('Removed places disappear from people’s saved lists.');
    }
    stdout.write('\nType $project to publish, or press Enter to stop: ');
    if (stdin.readLineSync()?.trim() != project) {
      stdout.writeln('\nStopped. Nothing was published.');
      return;
    }
    await plan.apply(client);
    stdout.writeln('\nPublished version ${plan.to}.');
  } finally {
    client.close();
  }
}

void _show(String title, List<String> ids) =>
    stdout.writeln('$title: ${ids.isEmpty ? 'none' : ids.join(', ')}');

String _signIn() {
  try {
    final result = Process.runSync('gcloud', ['auth', 'print-access-token']);
    final token = '${result.stdout}'.trim();
    if (result.exitCode == 0 && token.isNotEmpty) return token;
    throw const PublishRefused('Sign in first: gcloud auth login');
  } on ProcessException {
    throw const PublishRefused(
      'Publishing needs the Google Cloud CLI: https://cloud.google.com/sdk/docs/install',
    );
  }
}
