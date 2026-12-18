import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's real fonts, so text takes the space it takes on a phone.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  for (final entry in manifest) {
    if (entry case {
      'family': final String family,
      'fonts': final List<Object?> fonts,
    }) {
      final loader = FontLoader(family);
      for (final font in fonts) {
        if (font case {'asset': final String asset}) {
          loader.addFont(rootBundle.load(asset));
        }
      }
      await loader.load();
    }
  }
  await testMain();
}
