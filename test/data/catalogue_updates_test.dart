import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guida/data/app_storage.dart';
import 'package:guida/data/catalogue_repository.dart';
import 'package:guida/data/catalogue_source.dart';
import 'package:guida/data/catalogue_updates.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support.dart';

void main() {
  late FakeCatalogue source;
  late SharedPreferences preferences;

  /// A fresh start of the app, with whatever is on the phone.
  Future<ProviderContainer> open() async {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        campusDataProvider.overrideWith((ref) => campusData),
        catalogueSourceProvider.overrideWithValue(source),
      ],
    );
    addTearDown(container.dispose);
    await container.read(campusDataProvider.future);
    return container;
  }

  Future<UpdateStatus> check(ProviderContainer container) async {
    await container.read(catalogueUpdatesProvider.notifier).check();
    return container.read(catalogueUpdatesProvider);
  }

  int version(ProviderContainer container) =>
      container.read(catalogueProvider).version;

  final builtIn = campusData.catalogue.version;

  setUp(() async {
    source = FakeCatalogue();
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  test('a newer version is shown, kept and in the published order', () async {
    source.publish(newerContent(builtIn + 1));
    final app = await open();
    expect(await check(app), UpdateStatus.upToDate);
    expect(version(app), builtIn + 1);
    final departments = app.read(catalogueProvider).departments;
    expect(departments.first.name, 'Renamed');
    expect(
      departments.skip(1).map((department) => department.id),
      campusData.catalogue.departments.skip(1).map((item) => item.id),
    );

    source.online = false;
    final reopened = await open();
    expect(version(reopened), builtIn + 1);
    expect(await check(reopened), UpdateStatus.failed);
    expect(version(reopened), builtIn + 1);
  });

  test('the same or an older version costs one read', () async {
    source.publish(newerContent(builtIn));
    final app = await open();
    expect(await check(app), UpdateStatus.upToDate);
    expect(source.reads, 1);
    expect(app.read(catalogueProvider), campusData.catalogue);
  });

  test('nothing published, or a later format, changes nothing', () async {
    final app = await open();
    expect(await check(app), UpdateStatus.upToDate);
    source.publish(newerContent(builtIn + 1));
    source.documents['catalogue/meta']!['schema'] = 2;
    expect(await check(app), UpdateStatus.upToDate);
    expect(version(app), builtIn);
  });

  test('incomplete or broken updates are never used', () async {
    final damage = <String, void Function(Map<String, Json>)>{
      'missing department': (all) =>
          all.remove(all.keys.firstWhere((path) => path.startsWith('dep'))),
      'no buildings': (all) => all.remove('catalogue/buildings'),
      'old buildings': (all) => all['catalogue/buildings']!['version'] = 0,
      'old department': (all) => all.values.last['version'] = 0,
      'invalid place': (all) =>
          all.values.last['places'] = [<String, Object>{}],
      'version is text': (all) {
        for (final document in all.values) {
          document['version'] = 'two';
        }
      },
    };
    for (final MapEntry(key: name, value: harm) in damage.entries) {
      source.publish(newerContent(builtIn + 1));
      harm(source.documents);
      final app = await open();
      expect(await check(app), UpdateStatus.failed, reason: name);
      expect(app.read(catalogueProvider), campusData.catalogue, reason: name);
      expect(preferences.getKeys(), isEmpty, reason: name);
    }
  });

  test('a publish during the update is read again', () async {
    source
      ..publish(newerContent(builtIn + 1))
      ..beforeRead = (read) {
        if (read == 3) source.publish(newerContent(builtIn + 2));
      };
    final app = await open();
    expect(await check(app), UpdateStatus.upToDate);
    expect(version(app), builtIn + 2);
  });

  test('a failed update works when tried again', () async {
    source
      ..publish(newerContent(builtIn + 1))
      ..online = false;
    final app = await open();
    expect(await check(app), UpdateStatus.failed);
    source.online = true;
    expect(await check(app), UpdateStatus.upToDate);
    expect(version(app), builtIn + 1);
  });

  test('two checks at once become one', () async {
    final hold = Completer<void>();
    source.beforeRead = (_) => hold.future;
    final app = await open();
    final first = check(app);
    expect(await check(app), UpdateStatus.checking);
    hold.complete();
    await first;
    expect(source.reads, 1);
  });

  test('a damaged or older copy on the phone gives way', () async {
    for (final stored in [
      '{',
      '{"schema": 9}',
      jsonEncode(newerContent(builtIn)),
    ]) {
      await preferences.setString('catalogue', stored);
      expect(
        (await open()).read(catalogueProvider),
        campusData.catalogue,
        reason: stored.substring(0, 1),
      );
    }
  });
}
