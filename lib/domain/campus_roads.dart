import 'dart:math';
import 'dart:ui';

/// A way to walk, in map metres, starting at the walker.
class const CampusWalk({
  required final List<Offset> points,

  /// How far the first and last stretches are from any mapped road.
  required final double toRoad,
  required final double fromRoad,
}) {
  double get metres {
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += (points[i] - points[i - 1]).distance;
    }
    return total;
  }

  /// A straight line, with no road in between.
  bool get isDirect => points.length == 2;

  /// The place [metres] along the walk, kept within its ends.
  Offset _at(double metres) {
    var left = metres;
    for (var i = 1; i < points.length; i++) {
      final step = points[i] - points[i - 1];
      if (left <= step.distance && step.distance > 0) {
        return points[i - 1] + step * (max(left, 0) / step.distance);
      }
      left -= step.distance;
    }
    return points.last;
  }

  /// The first real turn on the roads, or null if it is straight on.
  ({double metres, bool left})? get nextTurn {
    const around = 12.0, sharp = 40 * pi / 180;
    var along = 0.0;
    for (var i = 1; i < points.length - 1; i++) {
      along += (points[i] - points[i - 1]).distance;
      // Joining and leaving the roads are not turns.
      if (along < toRoad + 5 || along > metres - fromRoad - 5) continue;
      // Measured over a few metres, because curves are many small corners.
      final before = points[i] - _at(along - around);
      final after = _at(along + around) - points[i];
      final angle = atan2(
        before.dx * after.dy - before.dy * after.dx,
        before.dx * after.dx + before.dy * after.dy,
      );
      if (angle.abs() > sharp) return (metres: along, left: angle < 0);
    }
    return null;
  }
}

/// The campus roads as one network, for finding a way on the phone.
class CampusRoads {
  /// [lines] are roads in map metres. Parts where [isOnCampus] is false are
  /// left out, so a route never leads outside the campus.
  factory(
    Iterable<List<Offset>> lines, {
    required bool Function(Offset) isOnCampus,
  }) {
    final parts = [
      for (final line in lines)
        for (var i = 1; i < line.length; i++)
          if (line[i] != line[i - 1] &&
              isOnCampus(line[i]) &&
              isOnCampus(line[i - 1]))
            (line[i - 1], line[i]),
    ];
    final corners = {
      for (final (a, b) in parts) ...[a, b],
    };
    final links = <Offset, Map<Offset, double>>{};
    for (final (a, b) in parts) {
      // The map is simplified, so a side road can end just beside this one.
      final joins = [
        for (final corner in corners)
          if (corner != a && corner != b)
            if (_nearest(corner, a, b) case final on
                when (on - corner).distance <= _gap)
              (corner, (on - a).distanceSquared),
      ]..sort((x, y) => x.$2.compareTo(y.$2));
      var last = a;
      for (final next in [for (final join in joins) join.$1, b]) {
        final metres = (next - last).distance;
        (links[last] ??= {})[next] = metres;
        (links[next] ??= {})[last] = metres;
        last = next;
      }
    }
    return CampusRoads._(_largest(links));
  }

  new _(this._links);

  static const _gap = 3.0;

  /// Within this distance, a long way round by road makes no sense.
  static const _close = 100.0;

  final Map<Offset, Map<Offset, double>> _links;

  late final _roads = [
    for (final MapEntry(key: a, value: next) in _links.entries)
      for (final b in next.keys)
        if (a.dx < b.dx || (a.dx == b.dx && a.dy < b.dy)) (a, b),
  ];

  CampusWalk walk(Offset from, Offset to) {
    final direct = CampusWalk(points: [from, to], toRoad: 0, fromRoad: 0);
    final apart = (to - from).distance;
    if (_roads.isEmpty || apart < 25) return direct;
    final start = _join(from), end = _join(to);
    final points = [from, start.on, ..._between(start, end), end.on, to];
    final walk = CampusWalk(
      points: [
        for (final (i, point) in points.indexed)
          if (i == 0 || point != points[i - 1]) point,
      ],
      toRoad: (start.on - from).distance,
      fromRoad: (end.on - to).distance,
    );
    return apart < _close && walk.metres > apart * 2 ? direct : walk;
  }

  /// The corners passed on the shortest way between two spots on the roads.
  List<Offset> _between(_OnRoad start, _OnRoad end) {
    if (start.road == end.road) return const [];
    final best = {
      for (final corner in [start.road.$1, start.road.$2])
        corner: (corner - start.on).distance,
    };
    final cameFrom = <Offset, Offset>{};
    final open = {...best.keys};
    while (open.isNotEmpty) {
      final here = open.reduce((a, b) => best[a]! <= best[b]! ? a : b);
      open.remove(here);
      for (final MapEntry(key: next, value: metres) in _links[here]!.entries) {
        final total = best[here]! + metres;
        if (total < (best[next] ?? double.infinity)) {
          best[next] = total;
          cameFrom[next] = here;
          open.add(next);
        }
      }
    }
    double whole(Offset corner) => best[corner]! + (corner - end.on).distance;
    final (a, b) = end.road;
    final way = [whole(a) <= whole(b) ? a : b];
    for (
      var corner = cameFrom[way.last];
      corner != null;
      corner = cameFrom[corner]
    ) {
      way.add(corner);
    }
    return way.reversed.toList();
  }

  _OnRoad _join(Offset point) {
    _OnRoad? best;
    for (final road in _roads) {
      final on = _nearest(point, road.$1, road.$2);
      if (best == null ||
          (on - point).distanceSquared < (best.on - point).distanceSquared) {
        best = (road: road, on: on);
      }
    }
    return best!;
  }

  static Offset _nearest(Offset point, Offset a, Offset b) {
    final line = b - a, to = point - a;
    final along = (to.dx * line.dx + to.dy * line.dy) / line.distanceSquared;
    return a + line * along.clamp(0.0, 1.0);
  }

  /// The main network. Roads that join nothing would strand the walker.
  static Map<Offset, Map<Offset, double>> _largest(
    Map<Offset, Map<Offset, double>> links,
  ) {
    var largest = <Offset>{};
    final left = {...links.keys};
    while (left.isNotEmpty) {
      final group = {left.first};
      final open = [left.first];
      while (open.isNotEmpty) {
        for (final next in links[open.removeLast()]!.keys) {
          if (group.add(next)) open.add(next);
        }
      }
      left.removeAll(group);
      if (group.length > largest.length) largest = group;
    }
    return {for (final corner in largest) corner: links[corner]!};
  }
}

typedef _OnRoad = ({(Offset, Offset) road, Offset on});
