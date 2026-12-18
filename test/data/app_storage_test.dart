import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guida/data/app_storage.dart';
import 'package:guida/data/maps_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences preferences;

  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  test('saved places and progress survive a restart', () {
    open()
      ..read(savedPlacesProvider.notifier).toggle('a')
      ..read(savedPlacesProvider.notifier).toggle('b')
      ..read(routeProgressProvider.notifier).reached('a/r', 4);
    final restarted = open();
    expect(restarted.read(savedPlacesProvider), ['b', 'a']);
    expect(restarted.read(routeProgressProvider), (route: 'a/r', step: 4));
  });

  test('recent places are unique, newest first and limited', () {
    final recent = open().read(recentPlacesProvider.notifier);
    for (var i = 0; i < 12; i++) {
      recent.opened('$i');
    }
    recent.opened('5');
    expect(preferences.getStringList('recent_places'), hasLength(10));
    expect(preferences.getStringList('recent_places')!.first, '5');
  });

  test('a long note is shortened and no personal data is added', () {
    open()
        .read(reportOutboxProvider.notifier)
        .add(.other, placeId: 'a', note: 'x' * 900);
    final report = jsonDecode(
      preferences.getStringList('report_outbox')!.single,
    ) as Map<String, Object?>;
    expect((report['note']! as String).length, ReportOutbox.noteLimit);
    expect(report.keys, {'kind', 'placeId', 'note', 'createdAt'});
  });

  test('each phone gets a walking link for its own map app', () {
    const point = (lat: 6.51, lng: 3.39);
    final apple = MapsLauncher.walkingTo(point, TargetPlatform.iOS);
    final android = MapsLauncher.walkingTo(point, TargetPlatform.android);
    expect(apple.queryParameters, {'daddr': '6.51,3.39', 'dirflg': 'w'});
    expect(android.queryParameters['destination'], '6.51,3.39');
    expect(android.queryParameters['travelmode'], 'walking');
  });
}
