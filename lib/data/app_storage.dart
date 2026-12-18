import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Reports and arrival answers wait here until sending is available.
class ReportOutbox extends StoredList {
  new() : super('report_outbox');

  static const noteLimit = 500;
  static const _most = 50;

  void add(
    ReportKind kind, {
    String? placeId,
    String? routeId,
    String note = '',
  }) {
    final text = note.trim();
    set(
      [
        jsonEncode({
          'kind': kind.name,
          'placeId': ?placeId,
          'routeId': ?routeId,
          if (text.isNotEmpty)
            'note': text.length > noteLimit
                ? text.substring(0, noteLimit)
                : text,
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
