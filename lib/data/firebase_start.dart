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

/// The Firebase project that places come from.
Future<FirebaseApp> startContentProject() async {
  await startFirebase();
  if (firestoreEmulator == null) return Firebase.app();
  // Phones start the main app from their own settings file, so the emulator
  // gets a second one. A "demo-" project can never reach real data.
  return Firebase.initializeApp(
    name: 'emulator',
    options: DefaultFirebaseOptions.currentPlatform.copyWith(
      projectId: 'demo-guida',
    ),
  );
}
