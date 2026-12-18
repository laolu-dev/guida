import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/place.dart';

/// Opens walking directions in the phone's own map app.
class MapsLauncher {
  static Uri walkingTo(GeoPoint point, TargetPlatform platform) {
    final target = '${point.lat},${point.lng}';
    return platform == TargetPlatform.iOS
        ? Uri.https('maps.apple.com', '/', {'daddr': target, 'dirflg': 'w'})
        : Uri.https('www.google.com', '/maps/dir/', {
            'api': '1',
            'destination': target,
            'travelmode': 'walking',
          });
  }

  Future<bool> open(GeoPoint point) async {
    try {
      return await launchUrl(
        walkingTo(point, defaultTargetPlatform),
        mode: .externalApplication,
      );
    } on Exception {
      return false;
    }
  }
}

final mapsLauncherProvider = Provider((ref) => MapsLauncher());
