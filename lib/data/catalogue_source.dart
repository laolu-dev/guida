import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_start.dart';

typedef Json = Map<String, Object?>;

/// Where published places come from. Replaced in tests.
abstract class CatalogueSource {
  Future<Json?> meta();
  Future<Json?> buildings();
  Future<List<Json>> departments();
}

final catalogueSourceProvider = Provider<CatalogueSource>(
  (ref) => _FirestoreCatalogue(),
);

class _FirestoreCatalogue implements CatalogueSource {
  static const _limit = Duration(seconds: 20);

  /// Always asks the server. The app keeps its own checked copy.
  static const _fresh = GetOptions(source: Source.server);

  FirebaseFirestore? _database;

  Future<FirebaseFirestore> _open() async {
    if (_database case final database?) return database;
    final database = FirebaseFirestore.instanceFor(
      app: await startContentProject(),
    );
    if (firestoreEmulator case (:final host, :final port)) {
      database.useFirestoreEmulator(host, port);
    }
    return _database = database;
  }

  Future<Json?> _document(String path) async {
    final database = await _open();
    return (await database.doc(path).get(_fresh).timeout(_limit)).data();
  }

  @override
  Future<Json?> meta() => _document('catalogue/meta');

  @override
  Future<Json?> buildings() => _document('catalogue/buildings');

  @override
  Future<List<Json>> departments() async {
    final database = await _open();
    final found = await database
        .collection('departments')
        .get(_fresh)
        .timeout(_limit);
    return [for (final document in found.docs) document.data()];
  }
}
