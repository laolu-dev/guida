import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_version.dart';

/// Small values kept on this phone. Replaced in `main` and in tests.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('Storage has not been opened.'),
);

abstract class StoredList(final String _key) extends Notifier<List<String>> {
  SharedPreferences get _storage => ref.read(sharedPreferencesProvider);

  @override
  List<String> build() =>
      ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const [];

  void set(List<String> value) {
    state = List.unmodifiable(value);
    _storage.setStringList(_key, value);
  }
}

class SavedPlaces extends StoredList {
  new() : super('saved_places');

  void toggle(String id) => set(
    state.contains(id)
        ? [...state.where((saved) => saved != id)]
        : [id, ...state],
  );
}

final savedPlacesProvider = NotifierProvider<SavedPlaces, List<String>>(
  SavedPlaces.new,
);

class RecentPlaces extends StoredList {
  new() : super('recent_places');

  static const limit = 10;

  void opened(String id) {
    if (state.firstOrNull == id) return;
    set([id, ...state.where((recent) => recent != id)].take(limit).toList());
  }

  void clear() => set(const []);
}

final recentPlacesProvider = NotifierProvider<RecentPlaces, List<String>>(
  RecentPlaces.new,
);

enum ReportKind { arrived, wrongDirections, movedOrClosed, missing, other }

/// Reports and arrival answers wait here until they are sent.
class ReportOutbox extends StoredList {
  new() : super('report_outbox');

  static const noteLimit = 500;
  static const _most = 50;

  @override
  List<String> build() => [
    for (final stored in super.build()) ?_readable(stored),
  ];

  /// Completes a report from before they were sent, and drops damaged ones.
  static String? _readable(String stored) {
    try {
      return switch (jsonDecode(stored)) {
        {'id': String _} => stored,
        final Map<String, Object?> old => jsonEncode({
          'id': _newId(),
          'appVersion': appVersion,
          ...old,
        }),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// Made once per report, so sending it twice cannot store it twice.
  static String _newId() {
    const letters = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return [
      for (var i = 0; i < 20; i++) letters[random.nextInt(letters.length)],
    ].join();
  }

  void remove(String id) =>
      set([...state.where((stored) => !_isFor(id, stored))]);

  void refused(String id, int times) => set([
    for (final stored in state)
      if (_isFor(id, stored))
        jsonEncode({
          ...jsonDecode(stored) as Map<String, Object?>,
          'refusals': times,
        })
      else
        stored,
  ]);

  static bool _isFor(String id, String stored) =>
      (jsonDecode(stored) as Map<String, Object?>)['id'] == id;

  void add(
    ReportKind kind, {
    String? placeId,
    String? routeId,
    String note = '',
  }) {
    var text = note.trim();
    if (text.length > noteLimit) {
      // Never cut an emoji in half.
      final cut = (text.codeUnitAt(noteLimit - 1) & 0xFC00) == 0xD800 ? 1 : 0;
      text = text.substring(0, noteLimit - cut);
    }
    set(
      [
        jsonEncode({
          'id': _newId(),
          'kind': kind.name,
          'placeId': ?placeId,
          'routeId': ?routeId,
          if (text.isNotEmpty) 'note': text,
          'appVersion': appVersion,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        }),
        ...state,
      ].take(_most).toList(),
    );
  }
}

final reportOutboxProvider = NotifierProvider<ReportOutbox, List<String>>(
  ReportOutbox.new,
);

/// The step reached on the last route, so a locked phone can resume.
class RouteProgress extends Notifier<({String route, int step})?> {
  static const _key = 'route_progress';

  @override
  ({String route, int step})? build() =>
      switch (ref.watch(sharedPreferencesProvider).getStringList(_key)) {
        [final route, final step] when int.tryParse(step) != null => (
          route: route,
          step: int.parse(step),
        ),
        _ => null,
      };

  void reached(String route, int step) {
    state = (route: route, step: step);
    ref.read(sharedPreferencesProvider).setStringList(_key, [route, '$step']);
  }

  void finish() {
    state = null;
    ref.read(sharedPreferencesProvider).remove(_key);
  }
}

final routeProgressProvider =
    NotifierProvider<RouteProgress, ({String route, int step})?>(
      RouteProgress.new,
    );
