import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guida/core/app_version.dart';
import 'package:guida/data/app_storage.dart';
import 'package:guida/data/report_sender.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support.dart';

void main() {
  late SharedPreferences preferences;
  late FakeReports sink;

  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        reportSinkProvider.overrideWithValue(sink),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  List<String> waiting(ProviderContainer app) => app.read(reportOutboxProvider);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    sink = FakeReports();
  });

  test('a report made offline is sent after a restart', () async {
    sink.online = false;
    open().read(reportSenderProvider)
      ..report(.arrived, placeId: 'a', routeId: 'r')
      ..report(.missing, note: 'A shop');
    await pumpEventQueue();
    sink.online = true;
    final app = open();
    expect(waiting(app), hasLength(2));
    await app.read(reportSenderProvider).send();
    expect(waiting(app), isEmpty);
    expect(preferences.getStringList('report_outbox'), isEmpty);
    // Oldest first.
    expect(sink.stored.values.map((report) => report['kind']), [
      'arrived',
      'missing',
    ]);
    expect(sink.stored.values.first.keys, {
      'kind', 'placeId', 'routeId', 'appVersion', 'createdAt', //
    });
  });

  test('a report whose answer was lost is not stored twice', () async {
    sink.online = false;
    final app = open();
    app.read(reportSenderProvider).report(.other, note: 'Hello');
    await pumpEventQueue();
    sink.online = true;
    final id = (jsonDecode(waiting(app).single) as Map<String, Object?>)['id'];
    sink.stored[id! as String] = {'kind': 'other'};
    for (var i = 0; i < 5; i++) {
      await app.read(reportSenderProvider).send();
    }
    expect(waiting(app), isEmpty);
    expect(sink.stored, hasLength(1));
  });

  test('a refused report does not hold up the others, and ends', () async {
    sink.refuses = true;
    final app = open();
    app.read(reportSenderProvider).report(.other, note: 'First');
    await pumpEventQueue();
    expect(waiting(app), hasLength(1));
    sink.refuses = false;
    app.read(reportSenderProvider).report(.other, note: 'Second');
    await pumpEventQueue();
    expect(waiting(app), isEmpty);
    expect(sink.stored, hasLength(2));
    expect(
      sink.stored.values.every((report) => !report.containsKey('refusals')),
      isTrue,
    );

    sink
      ..refuses = true
      ..tries = 0;
    app.read(reportSenderProvider).report(.other, note: 'Never');
    await pumpEventQueue();
    for (var i = 0; i < 9; i++) {
      await app.read(reportSenderProvider).send();
    }
    expect(waiting(app), isEmpty);
    expect(sink.tries, 5);
  });

  test('failing App Check never costs a report', () async {
    sink.passesAppCheck = false;
    final app = open();
    app.read(reportSenderProvider)
      ..report(.other, note: 'First')
      ..report(.other, note: 'Second');
    await pumpEventQueue();
    for (var i = 0; i < 9; i++) {
      await app.read(reportSenderProvider).send();
    }
    expect(waiting(app), hasLength(2));
    sink.passesAppCheck = true;
    await app.read(reportSenderProvider).send();
    expect(waiting(app), isEmpty);
    expect(sink.stored, hasLength(2));
  });

  test('reports from before sending existed are completed', () async {
    await preferences.setStringList('report_outbox', [
      '{',
      '{"kind":"arrived","placeId":"a","createdAt":"2026-12-18T09:00:00.000Z"}',
    ]);
    await open().read(reportSenderProvider).send();
    expect(sink.stored.keys.single, matches(r'^[a-z0-9]{20}$'));
    expect(sink.stored.values.single['appVersion'], appVersion);
  });

  test('a long note never ends in half an emoji', () async {
    open().read(reportSenderProvider).report(.other, note: 'x${'😀' * 400}');
    await pumpEventQueue();
    final note = sink.stored.values.single['note']! as String;
    expect(note.length, 499);
    expect(utf8.decode(utf8.encode(note)), note);
  });

  test('the version sent is the version of the app', () {
    expect(
      File('pubspec.yaml').readAsLinesSync(),
      contains('version: $appVersion'),
    );
  });
}
