import 'package:flutter_test/flutter_test.dart';
import 'package:guida/core/routing/router.dart';
import 'package:guida/data/catalogue_repository.dart';
import 'package:guida/data/catalogue_source.dart';
import 'package:guida/data/catalogue_updates.dart';

import '../support.dart';

void main() {
  final newer = campusData.catalogue.version + 1;

  testWidgets('settings offers another try after a failed update', (
    tester,
  ) async {
    final app = await tester.pumpGuida(at: Routes.settings);
    app.published
      ..publish(newerContent(newer))
      ..online = false;
    await app.container.read(catalogueUpdatesProvider.notifier).check();
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Couldn’t update. Showing places from'),
      findsOneWidget,
    );

    app.published.online = true;
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsNothing);
    expect(find.textContaining('Jan 5, 2027'), findsOneWidget);
  });

  testWidgets('an update never changes or closes a walk', (tester) async {
    final place = campusData.catalogue.places.firstWhere(
      (place) => place.routes.isNotEmpty,
    );
    final route = place.routes.first;
    final app = await tester.pumpGuida(
      at: Routes.directions(place.id, route.id),
    );
    expect(find.text(route.steps.first.text), findsOneWidget);

    final content = newerContent(newer);
    for (final department in content['departments']! as List<Object?>) {
      for (final raw in (department! as Json)['places']! as List<Object?>) {
        (raw! as Json)['routes'] = <Object?>[];
      }
    }
    app.published.publish(content);
    await app.container.read(catalogueUpdatesProvider.notifier).check();
    await tester.pumpAndSettle();
    expect(app.container.read(catalogueProvider).version, newer);
    expect(find.text(route.steps.first.text), findsOneWidget);
  });
}
