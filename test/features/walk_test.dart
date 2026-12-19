import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:guida/core/routing/router.dart';
import 'package:guida/data/location_service.dart';
import 'package:guida/domain/place.dart';
import 'package:material_ui/material_ui.dart';

import '../support.dart';

final _places = campusData.catalogue.places;
final Place goal = _places.firstWhere((place) => place.id == 'moremi');
final Place from = _places.firstWhere((place) => place.id == 'senate');

void main() {
  Future<TestApp> walk(
    WidgetTester tester, {
    LocationAccess? access,
    String? at,
  }) async {
    final app = await tester.pumpGuida(at: Routes.settings);
    app.location.access = access ?? LocationAllowed();
    app.router.go(at ?? Routes.walk(goal.id));
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('opens inside the app from a place', (tester) async {
    final app = await tester.pumpGuida(at: Routes.place(Routes.find, goal.id));
    app.location.access = LocationAllowed();
    await tester.ensureVisible(find.text('Walk there'));
    await tester.tap(find.text('Walk there'));
    await tester.pumpAndSettle();
    expect(find.text('Finding where you are…'), findsOneWidget);
    expect(app.awake.awake, isTrue);

    app.location.controller.add(from.position!);
    await tester.pumpAndSettle();
    expect(find.textContaining('${goal.name} is '), findsOneWidget);
    expect(find.bySemanticsLabel('Your position'), findsOneWidget);

    app.location.controller.add(goal.position!);
    await tester.pumpAndSettle();
    expect(find.text('You’re at ${goal.name}'), findsOneWidget);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Walk there'), findsOneWidget);
    expect(app.awake.awake, isFalse);
    expect(app.location.controller.hasListener, isFalse);
  });

  testWidgets('asks for the position with a reason first', (tester) async {
    final app = await walk(tester, access: LocationNotAsked());
    expect(app.location.requests, 0);
    expect(find.textContaining('It stays on this phone.'), findsOneWidget);
    await tester.tap(find.text('Use my position'));
    await tester.pumpAndSettle();
    expect(app.location.requests, 1);
    expect(app.location.controller.hasListener, isTrue);
  });

  testWidgets('still shows the place when location is refused', (tester) async {
    for (final access in [LocationBlocked(), LocationOff()]) {
      await walk(tester, access: access);
      expect(find.textContaining('The pin shows where it is'), findsOneWidget);
    }
  });

  testWidgets('waits for the walker to reach the campus', (tester) async {
    final app = await walk(tester);
    app.location.controller.add((lat: 6.6, lng: 3.35));
    await tester.pumpAndSettle();
    expect(find.text('You’re outside the campus'), findsOneWidget);
    app.location.controller.add(from.position!);
    await tester.pumpAndSettle();
    expect(find.textContaining('${goal.name} is '), findsOneWidget);
  });

  testWidgets('recovers when the position is lost', (tester) async {
    final app = await walk(tester);
    app.location.controller
      ..add(from.position!)
      ..addError(Exception('no signal'));
    await tester.pumpAndSettle();
    expect(find.text('Your position couldn’t be found'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    app.location.controller.add(from.position!);
    await tester.pumpAndSettle();
    expect(find.textContaining('${goal.name} is '), findsOneWidget);
  });

  testWidgets('follows the walker until the map is dragged', (tester) async {
    final app = await walk(tester);
    final dot = find.bySemanticsLabel('Your position');
    app.location.controller.add(from.position!);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Follow my position'));
    await tester.pumpAndSettle();
    final middle = tester.getCenter(dot);
    final next = (lat: from.position!.lat + 0.0002, lng: from.position!.lng);
    app.location.controller.add(next);
    await tester.pumpAndSettle();
    expect((tester.getCenter(dot) - middle).distance, lessThan(1));
    await tester.dragFrom(const Offset(100, 200), const Offset(0, 60));
    await tester.pumpAndSettle();
    app.location.controller.add(from.position!);
    await tester.pumpAndSettle();
    expect((tester.getCenter(dot) - middle).distance, greaterThan(20));
  });

  testWidgets('the walking card fits every window', (tester) async {
    for (final size in const [
      Size(320, 568),
      Size(844, 390),
      Size(1180, 820),
    ]) {
      for (final text in [1.0, 2.0]) {
        await tester.pumpWidget(const SizedBox());
        final app = await tester.pumpGuida(
          size: size,
          text: text,
          at: Routes.settings,
        );
        app.location.access = LocationAllowed();
        app.router.go(Routes.walk(goal.id));
        await tester.pumpAndSettle();
        app.location.controller.add(from.position!);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size $text');
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        expect(find.textContaining('${goal.name} is '), findsOneWidget);
      }
    }
  });

  testWidgets('a place with no position says so', (tester) async {
    final unknown = _places.firstWhere((place) => place.position == null);
    await walk(tester, at: Routes.walk(unknown.id));
    expect(find.textContaining('doesn’t know where'), findsOneWidget);
  });

  test('nothing in the app opens another app', () {
    final sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    for (final file in [...sources, File('pubspec.yaml')]) {
      expect(
        file.readAsStringSync(),
        isNot(matches(RegExp('url_launcher|launchUrl|maps\\.(apple|google)'))),
        reason: file.path,
      );
    }
  });
}
