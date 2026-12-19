import 'package:flutter_test/flutter_test.dart';
import 'package:guida/core/routing/router.dart';
import 'package:guida/data/app_storage.dart';
import 'package:guida/data/location_service.dart';
import 'package:guida/data/report_sender.dart';
import 'package:guida/domain/place.dart';
import 'package:guida/features/directions/road_painter.dart';
import 'package:material_ui/material_ui.dart';

import '../support.dart';

final Place routed = campusData.catalogue.places.firstWhere(
  (place) => place.routes.isNotEmpty,
);
final Place unrouted = campusData.catalogue.places.firstWhere(
  (place) => place.routes.isEmpty && place.position != null,
);
String get directions => Routes.directions(routed.id, routed.routes.first.id);

void main() {
  testWidgets('from search to arrival', (tester) async {
    final app = await tester.pumpGuida();
    await tester.enterText(find.byKey(const ValueKey('search')), routed.name);
    await tester.pumpAndSettle();
    await tester.tap(find.text(routed.name).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start directions'));
    await tester.tap(find.text('Start directions'));
    await tester.pumpAndSettle();
    expect(app.awake.awake, isTrue);

    final steps = routed.routes.first.steps;
    for (final (index, step) in steps.indexed) {
      expect(find.text('Step ${index + 1} of ${steps.length}'), findsOneWidget);
      expect(find.text(step.text), findsOneWidget);
      await tester.tap(
        find.text(index == steps.length - 1 ? 'I’m there' : 'Next'),
      );
      await tester.pumpAndSettle();
    }
    expect(find.text('Did you find ${routed.name}?'), findsOneWidget);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(app.awake.awake, isFalse);
    expect(app.container.read(routeProgressProvider), isNull);
    expect(app.container.read(recentPlacesProvider), [routed.id]);
  });

  testWidgets('the search field survives the header shrinking', (tester) async {
    await tester.pumpGuida();
    final field = find.byType(EditableText);
    final before = tester.state(field);
    await tester.tap(find.byKey(const ValueKey('search')));
    await tester.pumpAndSettle();
    expect(find.text('Where are\nyou going?'), findsNothing);
    expect(tester.state(field), same(before));
  });

  testWidgets('directions resume at the step reached', (tester) async {
    await tester.pumpGuida(
      stored: {
        'route_progress': ['${routed.id}/${routed.routes.first.id}', '3'],
      },
      at: directions,
    );
    expect(find.textContaining('Step 4 of'), findsOneWidget);
    await tester.tap(find.text('All steps'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(routed.routes.first.steps.first.text));
    await tester.pumpAndSettle();
    expect(find.textContaining('Step 1 of'), findsOneWidget);
  });

  testWidgets('the road jumps when motion is reduced', (tester) async {
    await tester.pumpGuida(at: directions, reduceMotion: true);
    await tester.tap(find.text('Next'));
    await tester.pump();
    final road = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<RoadPainter>()
        .single;
    expect(road.distance.value, road.shape.stopFor(1));
    expect(find.textContaining('Step 2 of'), findsOneWidget);
  });

  testWidgets('not finding a place opens a report', (tester) async {
    final app = await tester.pumpGuida(
      stored: {
        'route_progress': [
          '${routed.id}/${routed.routes.first.id}',
          '${routed.routes.first.steps.length}',
        ],
      },
      at: directions,
    );
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    final report = app.reports.stored.values.single;
    expect(report['kind'], 'wrongDirections');
    expect(report['placeId'], routed.id);
    expect(app.container.read(reportOutboxProvider), isEmpty);
  });

  testWidgets('a missing place can be reported with its name', (tester) async {
    final app = await tester.pumpGuida();
    await tester.enterText(find.byKey(const ValueKey('search')), 'zzzzqqq');
    await tester.pumpAndSettle();
    expect(find.textContaining('No place called “zzzzqqq”'), findsOneWidget);
    await tester.tap(find.text('Tell us what’s missing'));
    await tester.pumpAndSettle();
    expect(find.text('zzzzqqq'), findsWidgets);
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(app.reports.stored.values.single['note'], 'zzzzqqq');
  });

  testWidgets('settings shows reports that wait', (tester) async {
    final app = await tester.pumpGuida(at: Routes.settings);
    expect(find.textContaining('waiting to be sent'), findsNothing);
    app.reports.online = false;
    app.container
        .read(reportSenderProvider)
        .report(.movedOrClosed, placeId: routed.id);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 waiting to be sent.'), findsOneWidget);
    app.reports.online = true;
    // It tries again by itself.
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('waiting to be sent'), findsNothing);
    expect(app.reports.stored, hasLength(1));
  });

  testWidgets('a place can be saved, removed and restored', (tester) async {
    final app = await tester.pumpGuida(
      at: Routes.place(Routes.find, unrouted.id),
    );
    List<String> saved() => app.container.read(savedPlacesProvider);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved(), [unrouted.id]);
    await tester.tap(find.text('Saved').first);
    await tester.pumpAndSettle();
    expect(saved(), isEmpty);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(saved(), [unrouted.id]);
  });

  testWidgets('a saved place that has gone can be removed', (tester) async {
    final app = await tester.pumpGuida(
      at: Routes.saved,
      stored: {
        'saved_places': ['gone'],
      },
    );
    expect(find.text('This place is no longer listed.'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(app.container.read(savedPlacesProvider), isEmpty);
  });

  group('location', () {
    Future<void> locate(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Show my position'));
      await tester.pumpAndSettle();
    }

    testWidgets('is asked for with a reason, only after a tap', (tester) async {
      final app = await tester.pumpGuida(at: Routes.map);
      expect(app.location.requests, 0);
      await locate(tester);
      expect(app.location.requests, 0);
      expect(find.text('Your position stays on this phone.'), findsOneWidget);
      await tester.tap(find.text('Show my position'));
      await tester.pumpAndSettle();
      expect(app.location.requests, 1);
      app.location.controller.add(unrouted.position!);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Your position'), findsOneWidget);
    });

    testWidgets('stops when another tab is open', (tester) async {
      final app = await tester.pumpGuida(at: Routes.map);
      app.location.access = LocationAllowed();
      await locate(tester);
      expect(app.location.controller.hasListener, isTrue);
      await tester.tap(find.text('Saved'));
      await tester.pumpAndSettle();
      expect(app.location.controller.hasListener, isFalse);
      await tester.tap(find.text('Map'));
      await tester.pumpAndSettle();
      expect(app.location.controller.hasListener, isTrue);
    });

    testWidgets('outside the campus keeps the campus in view', (tester) async {
      final app = await tester.pumpGuida(at: Routes.map);
      app.location.access = LocationAllowed();
      await locate(tester);
      app.location.controller.add((lat: 6.6, lng: 3.35));
      await tester.pumpAndSettle();
      expect(find.text('You’re outside the campus map.'), findsOneWidget);
      expect(app.location.controller.hasListener, isFalse);
    });

    testWidgets('refused for good links to settings', (tester) async {
      final app = await tester.pumpGuida(at: Routes.map);
      app.location.access = LocationBlocked();
      await locate(tester);
      expect(find.text('Settings'), findsOneWidget);
    });
  });

  testWidgets('show on map selects the place', (tester) async {
    await tester.pumpGuida(at: Routes.place(Routes.find, unrouted.id));
    await tester.ensureVisible(find.text('Show on map'));
    await tester.tap(find.text('Show on map'));
    await tester.pumpAndSettle();
    expect(find.text('See details'), findsOneWidget);
    await tester.tap(find.text('See details'));
    await tester.pumpAndSettle();
    expect(find.text('No directions yet'), findsOneWidget);
  });

  testWidgets('wide windows show the list beside the place', (tester) async {
    await tester.pumpGuida(size: const Size(1180, 820));
    expect(find.text('Browse by faculty'), findsOneWidget);
    expect(find.byTooltip('Zoom in'), findsOneWidget);
  });
}
