import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Host and port of a local Firestore, for trying updates during development:
/// `flutter run --dart-define=FIRESTORE_EMULATOR=127.0.0.1:8085`
const _emulator = String.fromEnvironment('FIRESTORE_EMULATOR');

({String host, int port})? get firestoreEmulator =>
    switch (_emulator.split(':')) {
      [final host, final port] when !kReleaseMode => (
        host: host,
        port: int.parse(port),
      ),
      _ => null,
    };

/// Safe to call again, so a failed start can be retried.
Future<void> startFirebase() async {
  if (Firebase.apps.isNotEmpty) return;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

FirebaseFirestore? _firestore;

Future<FirebaseFirestore> openFirestore() async {
  if (_firestore case final open?) return open;
  final database = FirebaseFirestore.instanceFor(app: await _contentProject());
  // Another caller may have opened it in the meantime.
  if (_firestore case final open?) return open;
  if (firestoreEmulator case (:final host, :final port)) {
    database.useFirestoreEmulator(host, port);
  }
  return _firestore = database;
}

/// The Firebase project that holds places and reports.
Future<FirebaseApp> _contentProject() async {
  await startFirebase();
  if (firestoreEmulator == null) {
    await _startAppCheck();
    return Firebase.app();
  }
  // Phones start the main app from their own settings file, so the emulator
  // gets a second one. A "demo-" project can never reach real data.
  return Firebase.initializeApp(
    name: 'emulator',
    options: DefaultFirebaseOptions.currentPlatform.copyWith(
      projectId: 'demo-guida',
    ),
  );
}

/// Lets Firebase check that requests come from the real app. Release builds
/// are checked by Google Play or Apple. Other builds print a debug token, which
/// must be kept private and added in the Firebase console.
Future<void> _startAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kReleaseMode
          ? const AndroidPlayIntegrityProvider()
          : const AndroidDebugProvider(),
      providerApple: kReleaseMode
          ? const AppleAppAttestProvider()
          : const AppleDebugProvider(),
    );
  } on Exception catch (error) {
    // Firestore decides whether it accepts an app that is not checked.
    debugPrint('App Check is off: $error');
  }
}

/// Whether App Check accepts this copy of the app right now.
Future<bool> passesAppCheck() async {
  // The emulator does not use App Check.
  if (firestoreEmulator != null) return true;
  try {
    final token = await FirebaseAppCheck.instance.getToken().timeout(
      const Duration(seconds: 20),
    );
    return token != null;
  } on Exception catch (error) {
    debugPrint('App Check did not accept this app: $error');
    return false;
  }
}
