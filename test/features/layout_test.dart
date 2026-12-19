import 'package:flutter_test/flutter_test.dart';
import 'package:guida/core/routing/router.dart';
import 'package:material_ui/material_ui.dart';

import '../support.dart';
import 'flows_test.dart' show directions, routed, unrouted;

const _sizes = [
  Size(320, 568), Size(390, 844), Size(844, 390), //
  Size(744, 1133), Size(1133, 744), Size(1376, 1032),
];

final _arrived = {
  'route_progress': [
    '${routed.id}/${routed.routes.first.id}',
    '${routed.routes.first.steps.length}',
  ],
};

typedef _Screen = ({
  String at,
  Map<String, Object> stored,
  Future<void> Function(WidgetTester)? then,
});

_Screen _screen(
  String at, {
  Map<String, Object> stored = const {},
  Future<void> Function(WidgetTester)? then,
}) => (at: at, stored: stored, then: then);

final Map<String, _Screen> _screens = {
  'find': _screen(
    Routes.find,
    stored: {
      'recent_places': [routed.id],
    },
  ),
  'no match': _screen(
    Routes.find,
    then: (tester) =>
        tester.enterText(find.byKey(const ValueKey('search')), 'zzzzqqq'),
  ),
  'map': _screen(Routes.map),
  'saved empty': _screen(Routes.saved),
  'saved': _screen(
    Routes.saved,
    stored: {
      'saved_places': [routed.id, 'gone'],
    },
  ),
  'place': _screen(Routes.place(Routes.find, routed.id)),
  'place without steps': _screen(Routes.place(Routes.find, unrouted.id)),
  'place gone': _screen(Routes.place(Routes.find, 'gone')),
  'directions': _screen(directions),
  'all steps': _screen(
    directions,
    then: (tester) => tester.tap(find.text('All steps')),
  ),
  'arrived': _screen(directions, stored: _arrived),
  'report': _screen(Routes.report(placeId: routed.id)),
  'report missing': _screen(Routes.report()),
  'settings': _screen(Routes.settings),
  'walk': _screen(Routes.walk(unrouted.id)),
};

void main() {
  // Any overflow fails the test on its own.
  for (final MapEntry(key: name, value: screen) in _screens.entries) {
    for (final text in [1.0, 2.0]) {
      testWidgets('$name fits and is readable at ${text}x text', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        for (final size in _sizes) {
          for (final brightness in Brightness.values) {
            await tester.pumpWidget(const SizedBox());
            await tester.pumpGuida(
              size: size,
              text: text,
              brightness: brightness,
              stored: screen.stored,
              at: screen.at,
            );
            await screen.then?.call(tester);
            await tester.pumpAndSettle();
            final where = '$size ${brightness.name}';
            expect(tester.takeException(), isNull, reason: where);
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
              reason: where,
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
              reason: where,
            );
            if (text == 1) {
              await expectLater(
                tester,
                meetsGuideline(textContrastGuideline),
                reason: where,
              );
            }
          }
        }
        handle.dispose();
      });
    }
  }
}
