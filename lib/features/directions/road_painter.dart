import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/guida_theme.dart';
import '../../core/widgets/route_arrow.dart';
import '../../domain/road_shape.dart';

/// Draws the route sketch. The arrow stays upright and the road turns under it.
class RoadPainter({
  required final RoadShape shape,
  required final ValueListenable<double> distance,
  required final GuidaColors colors,
}) extends CustomPainter {
  this : super(repaint: distance);

  /// The part of the sketch that must stay visible around the arrow.
  static const _view = Rect.fromLTWH(-205, -225, 410, 312);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / _view.width).clamp(
      size.height / _view.height,
      double.infinity,
    );
    final at = shape.pointAt(distance.value);
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(colors.brand, .src)
      ..translate(size.width / 2, size.height - _view.bottom * scale)
      ..scale(scale)
      ..save()
      ..rotate(-shape.headingAt(distance.value))
      ..translate(-at.x, -at.y)
      ..drawPath(_path(shape.points), strokeOf(Colors.white, RoadShape.width))
      ..drawPath(
        _path(shape.walkedTo(distance.value)),
        strokeOf(colors.walked, RoadShape.width + 1),
      );
    final end = Offset(shape.points.last.x, shape.points.last.y);
    canvas
      ..drawCircle(end, 36, Paint()..color = GuidaColors.darkInk)
      ..drawCircle(end, 14, Paint()..color = Colors.white)
      ..restore();
    paintRouteArrow(canvas, gap: colors.brand);
  }

  static Path _path(List<RoadPoint> points) => Path()
    ..addPolygon([for (final point in points) Offset(point.x, point.y)], false);

  @override
  bool shouldRepaint(RoadPainter old) =>
      old.shape != shape || old.colors != colors;
}
