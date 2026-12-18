import 'dart:math';

import 'place.dart';

typedef RoadPoint = Point<double>;

/// The outline of a route, drawn from its turns and distances.
///
/// This is a sketch, not a map: lengths are squeezed so short and long steps
/// are both readable.
class RoadShape._({
  required final List<RoadPoint> points,
  required final List<double> _along,
  required final List<double> stops,
}) {
  static const width = 46.0;
  static const _corner = 42.0;
  static const _beforeCorner = 18.0;

  /// Full length of the road.
  double get length => _along.last;

  factory RoadShape(List<RouteStep> steps) {
    final corners = [const RoadPoint(0, 0)];
    var heading = -90.0;
    for (final (index, step) in steps.indexed) {
      heading += (step.turn ?? Turn.straight).degrees;
      final isLast = index == steps.length - 1;
      final reach = isLast && index > 0
          ? 110.0
          : min(230.0, 105 + (step.metres ?? 0) * 2.4);
      final angle = heading * pi / 180;
      corners.add(
        corners.last + RoadPoint(cos(angle) * reach, sin(angle) * reach),
      );
    }

    final points = [corners.first];
    final along = [0.0];
    final stops = [12.0];
    void add(RoadPoint point) {
      along.add(along.last + point.distanceTo(points.last));
      points.add(point);
    }

    for (var i = 1; i < corners.length; i++) {
      final corner = corners[i];
      if (i == corners.length - 1) {
        add(corner);
        break;
      }
      final start = _towards(corner, corners[i - 1], _corner);
      final end = _towards(corner, corners[i + 1], _corner);
      add(start);
      stops.add(along.last - _beforeCorner);
      for (var k = 1; k <= 10; k++) {
        final t = k / 10;
        final u = 1 - t;
        add(start * (u * u) + corner * (2 * u * t) + end * (t * t));
      }
    }
    return RoadShape._(points: points, along: along, stops: stops);
  }

  static RoadPoint _towards(RoadPoint from, RoadPoint to, double distance) =>
      from + (to - from) * (distance / from.distanceTo(to));

  /// Where the walker stands for [step]. Past the last step, the door.
  double stopFor(int step) => step < stops.length ? stops[step] : length;

  RoadPoint pointAt(double distance) {
    final d = distance.clamp(0.0, length);
    final i = max(1, _along.indexWhere((value) => value >= d));
    final part = (d - _along[i - 1]) / (_along[i] - _along[i - 1]);
    return points[i - 1] + (points[i] - points[i - 1]) * part;
  }

  /// Direction of travel in radians. Zero points up the screen.
  double headingAt(double distance) {
    final ahead = pointAt(distance + 12) - pointAt(distance - 12);
    return atan2(ahead.y, ahead.x) + pi / 2;
  }

  List<RoadPoint> walkedTo(double distance) => [
    for (final (index, point) in points.indexed)
      if (_along[index] < distance) point,
    pointAt(distance),
  ];
}
