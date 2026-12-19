import 'package:flutter_test/flutter_test.dart';
import 'package:guida/domain/campus_roads.dart';

import '../support.dart';

void main() {
  // A street going east, with a side street north that ends 2 m short of it.
  final roads = CampusRoads(const [
    [Offset.zero, Offset(400, 0)],
    [Offset(200, -2), Offset(200, -300)],
    // Joined to nothing.
    [Offset(0, 500), Offset(50, 500)],
    // Off campus.
    [Offset(400, 0), Offset(400, -300), Offset(200, -300)],
  ], isOnCampus: (point) => point.dx < 400 || point.dy == 0);

  test('follows the roads and names the turn', () {
    final walk = roads.walk(const Offset(20, 5), const Offset(210, -250));
    expect(walk.metres, closeTo(5 + 180 + 250 + 10, 3));
    expect(walk.toRoad, closeTo(5, 1));
    expect(walk.fromRoad, closeTo(10, 1));
    expect(walk.nextTurn?.left, isTrue);
    expect(walk.nextTurn?.metres, closeTo(185, 3));

    final back = roads.walk(const Offset(210, -250), const Offset(380, 5));
    expect(back.nextTurn?.left, isTrue);
    final west = roads.walk(const Offset(210, -250), const Offset(20, 5));
    expect(west.nextTurn?.left, isFalse);
  });

  test('a straight road has no turn', () {
    final walk = roads.walk(const Offset(20, 5), const Offset(380, -5));
    expect(walk.nextTurn, isNull);
    expect(walk.metres, closeTo(370, 1));
  });

  test('roads that join nothing are not used', () {
    final walk = roads.walk(const Offset(10, 480), const Offset(300, 5));
    expect(walk.toRoad, closeTo(480, 1));
  });

  test('a close spot is reached directly, not by a long way round', () {
    final walk = roads.walk(const Offset(250, -90), const Offset(170, -90));
    expect(walk.metres, 80);
    expect(
      CampusRoads(
        const [],
        isOnCampus: (_) => true,
      ).walk(Offset.zero, const Offset(900, 0)).isDirect,
      isTrue,
    );
  });

  test('every mapped place can be reached from every other', () {
    final map = campusData.map;
    final campus = map.layers.entries.first.value;
    final spots = {
      for (final place in campusData.catalogue.places)
        if (place.position case final position?)
          place.building.id: map.toMap(position),
    };
    expect(spots.length, greaterThan(15));
    final time = Stopwatch();
    var walks = 0;
    for (final MapEntry(key: a, value: from) in spots.entries) {
      for (final MapEntry(key: b, value: to) in spots.entries) {
        if (a == b) continue;
        time.start();
        final walk = map.roads.walk(from, to);
        time.stop();
        walks++;
        expect(walk.points.first, from);
        expect(walk.points.last, to);
        expect(walk.toRoad, lessThan(80), reason: '$a to $b');
        expect(walk.metres, lessThan(4000), reason: '$a to $b');
        expect(walk.points.every(campus.contains), isTrue);
        // The same way in both directions.
        expect(
          map.roads.walk(to, from).metres,
          closeTo(walk.metres, 0.5),
          reason: '$a to $b',
        );
      }
    }
    printOnFailure('$walks walks');
    expect(time.elapsedMilliseconds / walks, lessThan(50));
  });
}
