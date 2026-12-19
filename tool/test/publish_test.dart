// Needs the local emulator. See "Change the places" in README.md.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:guida/domain/catalogue_parser.dart';

import '../src/firestore_client.dart';
import '../src/publishing.dart';

const _project = 'demo-guida';
final _host = Platform.environment['FIRESTORE_EMULATOR_HOST']!;

Json _place(String id, {String name = 'Lab', Object? photo}) => {
  'id': id,
  'name': name,
  'aliases': ['ọ̀nà'],
  'buildingId': 'b',
  'floor': null,
  'photo': photo,
  'routes': [
    {
      'id': 'r',
      'from': {'label': 'Gate', 'lat': 6.517, 'lng': 3.39},
      'steps': [
        {'text': 'Walk on', 'turn': 'straight', 'metres': 20},
      ],
    },
  ],
};

Json _content(int version, Map<String, List<Json>> departments) => {
  'schema': 1,
  'version': version,
  'publishedAt': '2026-12-19',
  'buildings': [
    {'id': 'b', 'name': 'Block', 'lat': 6.517, 'lng': 3.39},
  ],
  'departments': [
    for (final MapEntry(key: id, value: places) in departments.entries)
      {'id': id, 'name': id, 'faculty': 'Science', 'places': places},
  ],
};

void main() {
  late FirestoreClient client;
  late Directory folder;

  setUp(() async {
    final http = HttpClient();
    final request = await http.deleteUrl(
      Uri.http(
        _host,
        '/emulator/v1/projects/$_project/databases/(default)/documents',
      ),
    );
    expect((await request.close()).statusCode, 200);
    http.close();
    client = FirestoreClient(
      project: _project,
      token: 'owner',
      emulator: _host,
    );
    folder = Directory.systemTemp.createTempSync('guida_publish');
  });
  tearDown(() {
    client.close();
    folder.deleteSync(recursive: true);
  });

  Future<PublishPlan> publish(Json content) async {
    final plan = await PublishPlan.make(content, client);
    await plan.apply(client);
    return plan;
  }

  /// Reads the published documents back into the form the app understands.
  Future<Json> published() async {
    final meta = (await client.read('catalogue/meta'))!.data;
    final buildings = (await client.read('catalogue/buildings'))!.data;
    final departments = [
      for (final document in (await client.list('departments')).values)
        document.data,
    ]..sort((a, b) => (a['order']! as int).compareTo(b['order']! as int));
    expect(departments, hasLength(meta['departmentCount']! as int));
    for (final data in [buildings, ...departments]) {
      expect(data.remove('version'), meta['version']);
    }
    for (final department in departments) {
      department.remove('order');
    }
    return {
      'schema': meta['schema'],
      'version': meta['version'],
      'publishedAt': meta['publishedAt'],
      ...buildings,
      'departments': departments,
    };
  }

  test('the real content arrives complete', () async {
    final content =
        jsonDecode(File('content/catalogue.json').readAsStringSync()) as Json;
    final plan = await publish(content);
    expect(plan.from, isNull);
    final copy = await published();
    expect(copy, content);
    expect(CatalogueParser().parse(copy).places, hasLength(plan.added.length));
  });

  test('an update changes, adds and removes places together', () async {
    await publish(
      _content(1, {
        'physics': [_place('same'), _place('edited')],
        'closed': [_place('gone')],
      }),
    );
    final next = _content(2, {
      'physics': [
        _place('same'),
        _place('edited', name: 'New lab'),
        _place('new'),
      ],
    });
    final plan = await publish(next);
    expect(
      (plan.from, plan.to, plan.added, plan.changed, plan.removed).toString(),
      '(1, 2, [new], [edited], [gone])',
    );
    expect(await published(), next);
  });

  test('a moved building counts as a change to its places', () async {
    final content = _content(1, {
      'physics': [_place('a')],
    });
    await publish(content);
    final moved = {
      ...content,
      'version': 2,
      'buildings': [
        {'id': 'b', 'name': 'Block', 'lat': 6.518, 'lng': 3.39},
      ],
    };
    expect((await PublishPlan.make(moved, client)).changed, ['a']);
  });

  test('an old or repeated version is refused', () async {
    final content = _content(5, {
      'physics': [_place('a')],
    });
    await publish(content);
    for (final version in [4, 5]) {
      await expectLater(
        PublishPlan.make({...content, 'version': version}, client),
        throwsA(isA<PublishRefused>()),
      );
    }
  });

  test('two people publishing at once cannot mix their changes', () async {
    for (final base in [0, 10]) {
      final mine = _content(base + 1, {
        'mine': [_place('mine')],
      });
      final theirs = _content(base + 2, {
        'theirs': [_place('theirs')],
      });
      final plan = await PublishPlan.make(mine, client);
      await publish(theirs);
      await expectLater(
        plan.apply(client),
        throwsA(
          isA<FirestoreException>().having(
            (error) => error.message,
            'message',
            contains('same time'),
          ),
        ),
      );
      expect(await published(), theirs);
    }
  });

  test('a department that is too large is refused', () {
    expect(
      () => documentsFor(
        _content(1, {
          'physics': [
            for (var i = 0; i < 3000; i++) _place('p$i', name: 'Lab $i' * 10),
          ],
        }),
      ),
      throwsA(isA<PublishRefused>()),
    );
  });

  Future<(int, String)> run(
    List<String> arguments, {
    String answer = '',
    bool emulator = true,
  }) async {
    final process = await Process.start(
      'dart',
      ['run', 'tool/publish.dart', ...arguments],
      environment: {
        for (final MapEntry(:key, :value) in Platform.environment.entries)
          if (emulator || key != 'FIRESTORE_EMULATOR_HOST') key: value,
      },
      includeParentEnvironment: false,
    );
    process.stdin.writeln(answer);
    await process.stdin.close();
    final (out, error, code) = await (
      utf8.decodeStream(process.stdout),
      utf8.decodeStream(process.stderr),
      process.exitCode,
    ).wait;
    return (code, '$out$error');
  }

  test('the command publishes only after the project is typed', () async {
    for (final answer in ['', 'yes', 'guida-a3f67']) {
      final (code, text) = await run(['--to', _project], answer: answer);
      expect(text, contains('Nothing was published'));
      expect(code, 0);
      expect(await client.read('catalogue/meta'), isNull);
    }
    final (code, text) = await run(['--to', _project], answer: _project);
    expect(text, contains('Published version'));
    expect(code, 0);
    expect(await client.read('catalogue/meta'), isNotNull);
  });

  test('the command keeps the emulator and the real project apart', () async {
    for (final (project, emulator) in [
      ('guida-a3f67', true),
      (_project, false),
    ]) {
      final (code, text) = await run(
        ['--to', project],
        answer: project,
        emulator: emulator,
      );
      expect(text, contains('"demo-" project'));
      expect(code, 1);
    }
  });

  test('the command refuses bad content and bad use', () async {
    final bad = {
      'not valid JSON': '{',
      'repeated': jsonEncode(
        _content(1, {
          'physics': [_place('a'), _place('a')],
        }),
      ),
      'assets/none.jpg': jsonEncode(
        _content(1, {
          'physics': [_place('a', photo: 'assets/none.jpg')],
        }),
      ),
    };
    for (final MapEntry(key: reason, value: content) in bad.entries) {
      final file = File('${folder.path}/content.json')
        ..writeAsStringSync(content);
      final (code, text) = await run([
        '--to',
        _project,
        '--content',
        file.path,
      ], answer: _project);
      expect(text, contains(reason));
      expect(code, 1);
    }
    expect(await client.read('catalogue/meta'), isNull);
    expect((await run(['--publish'])).$1, 64);
  });
}
