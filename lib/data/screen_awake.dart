import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on while directions are open.
class ScreenAwake {
  Future<void> set({required bool awake}) async {
    try {
      await WakelockPlus.toggle(enable: awake);
    } on PlatformException {
      // Directions still work if the phone refuses.
    }
  }
}

final screenAwakeProvider = Provider((ref) => ScreenAwake());
