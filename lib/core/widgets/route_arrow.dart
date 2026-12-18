import 'package:material_ui/material_ui.dart';

/// The arrow from the logo, pointing up, centred near its middle.
Path routeArrow() => Path()
  ..moveTo(0, -34)
  ..lineTo(27, 26)
  ..lineTo(0, 13)
  ..lineTo(-27, 26)
  ..close();

Paint strokeOf(Color color, double width) => Paint()
  ..color = color
  ..style = .stroke
  ..strokeWidth = width
  ..strokeCap = .round
  ..strokeJoin = .round;

/// Draws the arrow with a gap around it, as the logo does.
void paintRouteArrow(Canvas canvas, {required Color gap}) {
  final arrow = routeArrow();
  canvas
    ..drawPath(arrow, strokeOf(gap, 22))
    ..drawPath(arrow, strokeOf(Colors.white, 8))
    ..drawPath(arrow, Paint()..color = Colors.white);
}
