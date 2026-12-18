import 'package:flutter_test/flutter_test.dart';
import 'package:guida/main.dart' as app;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// The main journey on a real phone. Run it in flight mode:
/// `flutter test integration_test -d <device>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('find a place and follow it to the door', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('search')), 'civil staff');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Civil Engineering staff office'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start directions'));
    await tester.tap(find.text('Start directions'));
    await tester.pumpAndSettle();

    while (find.text('Next').evaluate().isNotEmpty) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('I’m there'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Did you find'), findsOneWidget);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Start directions'), findsOneWidget);
  });
}
