typedef GeoPoint = ({double lat, double lng});

/// The action a walker takes at the start of a step.
enum Turn {
  straight,
  left,
  right,
  slightLeft,
  slightRight,
  upstairs,
  downstairs,
  enter,
  arrive;

  /// Change of heading in degrees, clockwise.
  double get degrees => switch (this) {
    left => -90,
    right => 90,
    slightLeft => -35,
    slightRight => 35,
    straight || upstairs || downstairs || enter || arrive => 0,
  };
}

class const RouteStep({
  required final String text,
  final Turn? turn,
  final int? metres,
  final String? photo,
});

class const StartPoint({required final String label, final GeoPoint? position});

class const WalkingRoute({
  required final String id,
  required final StartPoint from,
  required final List<RouteStep> steps,
});

class const Building({
  required final String id,
  required final String name,
  final GeoPoint? position,
});

class const Place({
  required final String id,
  required final String name,
  required final Building building,
  required final String department,
  required final String faculty,
  final List<String> aliases = const [],
  final String? floor,
  final String? photo,
  final List<WalkingRoute> routes = const [],
}) {
  GeoPoint? get position => building.position;

  /// One line that tells similar places apart, without repeating the name.
  String get summary {
    if (faculty == Catalogue.generalGroup) {
      return department == 'Halls' ? 'Campus hall' : generalLabel;
    }
    final isFacultyOffice = department == 'Faculty office';
    if (building.name == name) {
      return isFacultyOffice ? department : 'Faculty of $faculty';
    }
    return [
      building.name,
      if (floor case final floor?) floor,
      if (!isFacultyOffice && !building.name.contains(department)) department,
    ].join(', ');
  }

  static const generalLabel = 'Around campus';

  WalkingRoute? routeById(String id) =>
      routes.where((route) => route.id == id).firstOrNull;
}

class const Department({
  required final String id,
  required final String name,
  required final String faculty,
  required final List<Place> places,
});

class Catalogue({
  required final int version,
  required final DateTime publishedAt,
  required final List<Department> departments,
}) {
  /// Places that belong to no faculty, such as the library.
  static const generalGroup = 'Around campus';

  late final List<Place> places = [
    for (final department in departments) ...department.places,
  ]..sort((a, b) => a.name.compareTo(b.name));

  late final Map<String, Place> _byId = {
    for (final place in places) place.id: place,
  };

  Place? placeById(String id) => _byId[id];

  /// Departments with places, grouped by faculty. General places come last.
  late final List<({String name, List<Department> departments})> faculties =
      () {
        final groups = <String, List<Department>>{};
        for (final department in departments) {
          if (department.places.isEmpty) continue;
          (groups[department.faculty] ??= []).add(department);
        }
        final names = groups.keys.toList()
          ..sort(
            (a, b) => switch ((a == generalGroup, b == generalGroup)) {
              (true, false) => 1,
              (false, true) => -1,
              _ => a.compareTo(b),
            },
          );
        return [
          for (final name in names) (name: name, departments: groups[name]!),
        ];
      }();
}
