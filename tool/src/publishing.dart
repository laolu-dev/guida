import 'dart:convert';

import 'package:guida/domain/catalogue_parser.dart';

import 'firestore_client.dart';

typedef Json = Map<String, Object?>;

class const PublishRefused(final String message) implements Exception {
  @override
  String toString() => message;
}

/// The documents for one version of the content, by path.
///
/// Every document carries the version, so the app can tell when it has read a
/// mix of two versions.
Map<String, Json> documentsFor(Json content) {
  CatalogueParser().parse(content);
  final version = content['version'];
  final departments = (content['departments']! as List<Object?>).cast<Json>();
  final documents = <String, Json>{
    'catalogue/meta': {
      'schema': content['schema'],
      'version': version,
      'publishedAt': content['publishedAt'],
      'departmentCount': departments.length,
    },
    'catalogue/buildings': {
      'version': version,
      'buildings': content['buildings'],
    },
    for (final (order, department) in departments.indexed)
      'departments/${department['id']}': {
        ...department,
        'version': version,
        'order': order,
      },
  };
  for (final MapEntry(key: path, value: data) in documents.entries) {
    final size = utf8.encode(jsonEncode(data)).length;
    if (size > maxBytes) {
      throw PublishRefused(
        '"$path" is ${size ~/ 1000} KB. The most allowed is '
        '${maxBytes ~/ 1000} KB.',
      );
    }
  }
  return documents;
}

/// Half of Firestore's limit for one document.
const maxBytes = 500 * 1000;

/// What publishing would do, worked out before anything is written.
class PublishPlan._({
  required final Map<String, Json> _documents,
  required final Document? _meta,
  required final List<String> _removedDepartments,

  /// The version people have now, or null before the first publish.
  required final int? from,
  required final int to,
  required final List<String> added,
  required final List<String> changed,
  required final List<String> removed,
}) {
  static Future<PublishPlan> make(Json content, FirestoreClient client) async {
    final documents = documentsFor(content);
    final (meta, departments, buildings) = await (
      client.read('catalogue/meta'),
      client.list('departments'),
      client.read('catalogue/buildings'),
    ).wait;
    final from = meta?.data['version'] as int?;
    final to = content['version']! as int;
    if (from != null && to <= from) {
      throw PublishRefused(
        'Version $from is already published. Set "version" to ${from + 1} '
        'or higher in the content.',
      );
    }
    final before = _places(
      departments.values.map((document) => document.data),
      buildings?.data['buildings'],
    );
    final after = _places(
      (content['departments']! as List<Object?>).cast<Json>(),
      content['buildings'],
    );
    return PublishPlan._(
      documents: documents,
      meta: meta,
      removedDepartments: [
        for (final id in departments.keys)
          if (!documents.containsKey('departments/$id')) 'departments/$id',
      ],
      from: from,
      to: to,
      added: [...after.keys.where((id) => !before.containsKey(id))],
      changed: [
        for (final MapEntry(key: id, :value) in after.entries)
          if (before[id] case final old? when old != value) id,
      ],
      removed: [...before.keys.where((id) => !after.containsKey(id))],
    );
  }

  /// Everything changes together, so nobody ever sees half an update.
  Future<void> apply(FirestoreClient client) => client.commit(
    set: _documents,
    delete: _removedDepartments,
    guard: 'catalogue/meta',
    guardSeen: _meta,
  );

  /// Each place as text, with all that people see about it.
  static Map<String, String> _places(
    Iterable<Json> departments,
    Object? buildings,
  ) {
    final byId = {
      for (final building in (buildings as List<Object?>? ?? const []))
        (building! as Json)['id']: building,
    };
    return {
      for (final department in departments)
        for (final raw in department['places']! as List<Object?>)
          if (raw case final Json place)
            place['id']! as String: jsonEncode(
              _sorted([
                department['name'],
                department['faculty'],
                place,
                byId[place['buildingId']],
              ]),
            ),
    };
  }

  /// Firestore does not keep the order of fields.
  static Object? _sorted(Object? value) => switch (value) {
    final Json map => {
      for (final key in map.keys.toList()..sort()) key: _sorted(map[key]),
    },
    final List<Object?> list => [for (final item in list) _sorted(item)],
    final int number => number.toDouble(),
    _ => value,
  };
}
