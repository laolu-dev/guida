import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/app_storage.dart';
import 'data/catalogue_repository.dart';
import 'data/catalogue_updates.dart';
import 'data/firebase_start.dart';
import 'data/report_sender.dart';
import 'features/settings/settings_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicence();
  final preferences = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const GuidaApp()),
  );
  // After the first screen, so a poor connection never delays opening.
  unawaited(_goOnline(container));
}

Future<void> _goOnline(ProviderContainer container) async {
  await _startCrashReports();
  // Updates are compared with the built-in places, so those come first.
  await container.read(campusDataProvider.future);
  await container.read(catalogueUpdatesProvider.notifier).check();
  final reports = container.read(reportSenderProvider);
  await reports.send();
  // Lives as long as the app.
  AppLifecycleListener(onResume: reports.send);
}

/// Crash reports are helpful, but the app must open without them.
Future<void> _startCrashReports() async {
  try {
    await startFirebase();
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);
    if (!kReleaseMode) return;
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  } on Exception catch (error) {
    debugPrint('Crash reports are off: $error');
  }
}
