import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/catalogue_parser.dart';
import '../domain/place.dart';
import 'app_storage.dart';
import 'catalogue_repository.dart';
import 'catalogue_source.dart';

/// The last update downloaded to this phone, or null when there is none.
class DownloadedCatalogue extends Notifier<Catalogue?> {
  static const _key = 'catalogue';

  @override
  Catalogue? build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(_key);
    if (stored == null) return null;
    try {
      return CatalogueParser().parse(jsonDecode(stored));
    } on Exception {
      // Kept by another version of the app. The built-in copy takes over.
      return null;
    }
  }

  /// Throws, and keeps the current places, if [content] is not valid.
  Future<void> replace(Json content) async {
    final catalogue = CatalogueParser().parse(content);
    await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(content));
    state = catalogue;
  }
}

final downloadedCatalogueProvider =
    NotifierProvider<DownloadedCatalogue, Catalogue?>(DownloadedCatalogue.new);

enum UpdateStatus { notChecked, checking, upToDate, failed }

/// Looks for newer places. The app stays usable whatever happens here.
class CatalogueUpdates extends Notifier<UpdateStatus> {
  @override
  UpdateStatus build() => .notChecked;

  Future<void> check() async {
    if (state == .checking) return;
    state = .checking;
    try {
      await _update();
      state = .upToDate;
    } catch (error) {
      // Being offline is normal, and a bad update must never stop the app.
      debugPrint('Places were not updated: $error');
      state = .failed;
    }
  }

  Future<void> _update() async {
    for (var attempt = 1; ; attempt++) {
      final meta = await _source.meta();
      if (meta == null) return; // Nothing is published yet.
      // A later format needs a later app.
      if (meta['schema'] != CatalogueParser.schema) return;
      if (meta['version'] case final int version
          when version <= ref.read(catalogueProvider).version) {
        return;
      }
      final (buildings, departments) = await (
        _source.buildings(),
        _source.departments(),
      ).wait;
      if (_assemble(meta, buildings, departments) case final content?) {
        return ref.read(downloadedCatalogueProvider.notifier).replace(content);
      }
      // Something was published while reading, so read it all again.
      if (attempt == 2) throw const FormatException('The parts do not match.');
    }
  }

  CatalogueSource get _source => ref.read(catalogueSourceProvider);

  /// Puts the documents back together, or null if they are from different
  /// versions or some are missing.
  static Json? _assemble(Json meta, Json? buildings, List<Json> departments) {
    final version = meta['version'];
    final complete =
        buildings?['version'] == version &&
        departments.length == meta['departmentCount'] &&
        departments.every((department) => department['version'] == version);
    if (!complete) return null;
    int order(Json department) => switch (department['order']) {
      final int order => order,
      _ => 0,
    };
    return {
      'schema': meta['schema'],
      'version': version,
      'publishedAt': meta['publishedAt'],
      'buildings': buildings!['buildings'],
      'departments': departments.toList()
        ..sort((a, b) => order(a).compareTo(order(b))),
    };
  }
}

final catalogueUpdatesProvider =
    NotifierProvider<CatalogueUpdates, UpdateStatus>(CatalogueUpdates.new);
