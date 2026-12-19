import 'place.dart';

/// Every problem found in a catalogue, so a maintainer can fix them together.
class const CatalogueFormatException(final List<String> problems)
    implements Exception {
  @override
  String toString() => 'Invalid catalogue:\n- ${problems.join('\n- ')}';
}

/// Reads and checks campus content. The publish tool and the app share it, so
/// the app never shows content the tool would refuse.
class CatalogueParser {
  static const schema = 1;

  /// A box around the Akoka campus. Positions outside it are mistakes.
  static const _south = 6.505, _north = 6.525, _west = 3.383, _east = 3.405;

  final _problems = <String>[];
  final _ids = <String>{};

  Catalogue parse(Object? json) {
    if (json
        case {
          'schema': schema,
          'version': final int version,
          'publishedAt': final String published,
          'buildings': final List<Object?> buildings,
          'departments': final List<Object?> departments,
        }
        when DateTime.tryParse(published) != null) {
      final known = {
        for (final raw in buildings)
          if (_building(raw) case final building?) building.id: building,
      };
      final parsed = [for (final raw in departments) ?_department(raw, known)];
      if (parsed.every((department) => department.places.isEmpty)) {
        _problems.add('There are no places.');
      }
      if (_problems.isNotEmpty) throw CatalogueFormatException(_problems);
      return Catalogue(
        version: version,
        publishedAt: DateTime.parse(published),
        departments: parsed,
      );
    }
    throw const CatalogueFormatException([
      'The file needs schema 1, a version, a date, buildings and departments.',
    ]);
  }

  Building? _building(Object? raw) {
    if (raw case {'id': final String id, 'name': final String name}
        when _hasText(id) && _hasText(name)) {
      _claim('building', id);
      return Building(
        id: id,
        name: name,
        position: _position(raw, 'Building "$id"'),
      );
    }
    _problems.add('A building has no id or name.');
    return null;
  }

  Department? _department(Object? raw, Map<String, Building> buildings) {
    if (raw
        case {
          'id': final String id,
          'name': final String name,
          'faculty': final String faculty,
          'places': final List<Object?> places,
        }
        when _hasText(id) && _hasText(name) && _hasText(faculty)) {
      _claim('department', id);
      return Department(
        id: id,
        name: name,
        faculty: faculty,
        places: [
          for (final place in places) ?_place(place, buildings, name, faculty),
        ],
      );
    }
    _problems.add('A department has no id, name, faculty or places.');
    return null;
  }

  Place? _place(
    Object? raw,
    Map<String, Building> buildings,
    String department,
    String faculty,
  ) {
    if (raw
        case {
          'id': final String id,
          'name': final String name,
          'buildingId': final String buildingId,
          'routes': final List<Object?> routes,
        }
        when _hasText(id) && _hasText(name)) {
      _claim('place', id);
      final building = buildings[buildingId];
      if (building == null) {
        _problems.add('Place "$id" uses unknown building "$buildingId".');
        return null;
      }
      return Place(
        id: id,
        name: name,
        building: building,
        department: department,
        faculty: faculty,
        aliases: switch (raw['aliases']) {
          final List<Object?> list => list.whereType<String>().toList(),
          _ => const [],
        },
        floor: _text(raw['floor']),
        photo: _text(raw['photo']),
        routes: [for (final route in routes) ?_route(route, id)],
      );
    }
    _problems.add(
      'A place in "$department" has no id, name, building or routes.',
    );
    return null;
  }

  WalkingRoute? _route(Object? raw, String place) {
    if (raw
        case {
          'id': final String id,
          'from':
              {'label': final String label} && final Map<String, Object?> from,
          'steps': final List<Object?> steps,
        }
        when _hasText(id) && _hasText(label)) {
      _claim('route', id, within: '$place/');
      if (steps.isEmpty) _problems.add('Route "$place/$id" has no steps.');
      return WalkingRoute(
        id: id,
        from: StartPoint(
          label: label,
          position: _position(from, 'Route "$place/$id"'),
        ),
        steps: [
          for (final (index, step) in steps.indexed)
            ?_step(step, '$place/$id step ${index + 1}'),
        ],
      );
    }
    _problems.add('A route to "$place" has no id, starting point or steps.');
    return null;
  }

  RouteStep? _step(Object? raw, String where) {
    if (raw case {'text': final String text} when _hasText(text)) {
      final metres = raw['metres'];
      if (metres != null && (metres is! int || metres < 1 || metres > 1000)) {
        _problems.add('$where needs a distance from 1 to 1000 metres.');
      }
      return RouteStep(
        text: text,
        // A turn this version does not know still shows its text.
        turn: Turn.values.asNameMap()[raw['turn']],
        metres: metres is int ? metres : null,
        photo: _text(raw['photo']),
      );
    }
    _problems.add('$where has no text.');
    return null;
  }

  GeoPoint? _position(Map<Object?, Object?> raw, String where) {
    switch ((raw['lat'], raw['lng'])) {
      case (null, null):
        return null;
      case (final num lat, final num lng)
          when lat >= _south && lat <= _north && lng >= _west && lng <= _east:
        return (lat: lat.toDouble(), lng: lng.toDouble());
      default:
        _problems.add('$where has a position outside the campus.');
        return null;
    }
  }

  /// Reports and Firestore accept only this shape.
  static final _idShape = RegExp(r'^[a-z0-9-]{1,80}$');

  void _claim(String kind, String id, {String within = ''}) {
    if (!_idShape.hasMatch(id)) {
      _problems.add(
        'The $kind id "$id" may only have lowercase letters, digits and hyphens.',
      );
    }
    if (!_ids.add('$kind:$within$id')) {
      _problems.add('The $kind id "$within$id" is repeated.');
    }
  }

  static bool _hasText(String value) => value.trim().isNotEmpty;

  static String? _text(Object? value) =>
      value is String && _hasText(value) ? value : null;
}
