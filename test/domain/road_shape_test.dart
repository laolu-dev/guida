import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:guida/domain/place.dart';
import 'package:guida/domain/road_shape.dart';

import '../support.dart';

RouteStep _step(Turn? turn, [int? metres]) =>
    RouteStep(text: 'Go', turn: turn, metres: metres);

void main() {
  test('a left turn goes left and a right turn goes right', () {
    final left = RoadShape([_step(.straight, 20), _step(.left)]);
    final right = RoadShape([_step(.straight, 20), _step(.right)]);
    expect(left.points.last.x, lessThan(0));
    expect(right.points.last.x, greaterThan(0));
    expect(right.headingAt(right.length), closeTo(pi / 2, 0.01));
  });

  test('longer steps make longer roads, up to a limit', () {
    double length(int metres) =>
        RoadShape([_step(.straight, metres), _step(.straight)]).length;
    expect(length(40), greaterThan(length(10)));
    expect(length(900), length(500));
  });

  test('works with one step and with unknown turns', () {
    final road = RoadShape([_step(null)]);
    expect(road.length, greaterThan(0));
    expect(road.stopFor(1), road.length);
  });

  test('every real route moves forward at each step', () {
    for (final place in campusData.catalogue.places) {
      for (final route in place.routes) {
        final road = RoadShape(route.steps);
        for (var i = 0; i < route.steps.length; i++) {
          expect(road.stopFor(i + 1), greaterThan(road.stopFor(i)));
        }
      }
    }
  });
}
