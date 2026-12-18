import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/place.dart';

sealed class LocationAccess;

final class LocationAllowed extends LocationAccess;

/// Not asked yet, or refused once. The phone will ask if requested.
final class LocationNotAsked extends LocationAccess;

/// Refused for good. Only the phone's settings can change it.
final class LocationBlocked extends LocationAccess;

/// Location is switched off for the whole phone.
final class LocationOff extends LocationAccess;

class LocationService {
  Future<LocationAccess> check() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationOff();
    return _access(await Geolocator.checkPermission());
  }

  Future<LocationAccess> request() async =>
      _access(await Geolocator.requestPermission());

  Stream<GeoPoint> positions() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(distanceFilter: 5),
  ).map((position) => (lat: position.latitude, lng: position.longitude));

  Future<void> openSettings() => Geolocator.openAppSettings();

  static LocationAccess _access(LocationPermission permission) =>
      switch (permission) {
        .always || .whileInUse => LocationAllowed(),
        .deniedForever => LocationBlocked(),
        .denied || .unableToDetermine => LocationNotAsked(),
      };
}

final locationServiceProvider = Provider((ref) => LocationService());
