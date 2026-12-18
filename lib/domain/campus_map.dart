import 'dart:math';
import 'dart:ui';

import 'place.dart';

/// Campus shapes in metres from [origin], with y pointing south.
class CampusMap({
  required final GeoPoint origin,
  required final String credit,
  required final Map<MapLayer, Path> layers,
}) {
  /// The part of the plane that can be shown.
  static const bounds = Rect.fromLTRB(-100, -120, 2210, 2210);

  /// The main academic area, shown first.
  static const start = Rect.fromLTRB(1090, 20, 1910, 780);

  factory fromJson(Object? json) {
    if (json case {
      'credit': final String credit,
      'origin': {'lat': final num lat, 'lng': final num lng},
      'layers': final Map<String, Object?> layers,
    }) {
      return CampusMap(
        origin: (lat: lat.toDouble(), lng: lng.toDouble()),
        credit: credit,
        layers: {
          for (final layer in MapLayer.values)
            if (layers[layer.name] case final String shapes)
              layer: _path(shapes),
        },
      );
    }
    throw const FormatException('The campus map cannot be read.');
  }

  static Path _path(String shapes) {
    final path = Path();
    for (final shape in shapes.split('M')) {
      if (shape.isEmpty) continue;
      final closed = shape.endsWith('z');
      final points = [
        for (final pair
            in (closed ? shape.substring(0, shape.length - 1) : shape).split(
              ' ',
            ))
          if (pair.split(',') case [final x, final y])
            Offset(double.parse(x), double.parse(y)),
      ];
      path.addPolygon(points, closed);
    }
    return path;
  }

  Offset toMap(GeoPoint point) => Offset(
    (point.lng - origin.lng) * 111320 * cos(6.515 * pi / 180),
    (origin.lat - point.lat) * 110574,
  );

  bool contains(GeoPoint point) =>
      layers[MapLayer.campus]?.contains(toMap(point)) ?? false;
}

/// Layers in drawing order.
enum MapLayer { campus, pitch, water, path, minor, main, buildings }
