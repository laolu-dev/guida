import 'dart:convert';
import 'dart:io';

typedef Document = ({Map<String, Object?> data, String updateTime});

class const FirestoreException(final String message) implements Exception {
  @override
  String toString() => message;
}

/// The few Firestore calls that publishing needs, through its REST API.
class FirestoreClient({
  required final String project,
  required final String _token,

  /// Host and port of a local emulator, or null for the real service.
  final String? emulator,
}) {
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 15);

  late final _root = 'projects/$project/databases/(default)/documents';

  Uri _url(String path, [Map<String, String>? query]) => switch (emulator) {
    final host? => Uri.http(host, '/v1/$_root$path', query),
    null => Uri.https('firestore.googleapis.com', '/v1/$_root$path', query),
  };

  Future<Document?> read(String path) async =>
      switch (await _send('GET', _url('/$path'))) {
        final Map<String, Object?> json => _document(json),
        _ => null,
      };

  /// Every document in a collection, by ID.
  Future<Map<String, Document>> list(String collection) async {
    final found = <String, Document>{};
    String? page;
    do {
      final json = await _send(
        'GET',
        _url('/$collection', {'pageSize': '300', 'pageToken': ?page}),
      );
      for (final raw in (json?['documents'] as List<Object?>? ?? const [])) {
        final document = raw! as Map<String, Object?>;
        final id = (document['name']! as String).split('/').last;
        found[id] = _document(document);
      }
      page = json?['nextPageToken'] as String?;
    } while (page != null && page.isNotEmpty);
    return found;
  }

  /// Applies every change, or none of them. [guard] must not have changed
  /// since it was read as [guardSeen].
  Future<void> commit({
    required Map<String, Map<String, Object?>> set,
    required Iterable<String> delete,
    required String guard,
    required Document? guardSeen,
  }) async {
    await _send('POST', _url(':commit'), {
      'writes': [
        for (final MapEntry(key: path, value: data) in set.entries)
          {
            'update': {
              'name': '$_root/$path',
              'fields': _encode(data)['mapValue']['fields'],
            },
            if (path == guard)
              'currentDocument': guardSeen == null
                  ? {'exists': false}
                  : {'updateTime': guardSeen.updateTime},
          },
        for (final path in delete) {'delete': '$_root/$path'},
      ],
    });
  }

  static const _clash =
      'Someone else published at the same time. Nothing was changed.';

  void close() => _http.close(force: true);

  Future<Map<String, Object?>?> _send(
    String method,
    Uri url, [
    Object? body,
  ]) async {
    final request = await _http.openUrl(method, url);
    request.headers.set('Authorization', 'Bearer $_token');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 30));
    final text = await utf8.decodeStream(response);
    if (response.statusCode == 404 && method == 'GET') return null;
    if (response.statusCode != 200) {
      throw FirestoreException(switch (response.statusCode) {
        401 => 'Google did not accept the sign-in. Sign in again.',
        403 => 'This Google account may not change "$project".',
        409 => _clash,
        400 when text.contains('FAILED_PRECONDITION') => _clash,
        final code => 'Firestore answered $code: $text',
      });
    }
    return jsonDecode(text) as Map<String, Object?>;
  }

  static Document _document(Map<String, Object?> json) => (
    data: {
      for (final MapEntry(:key, :value)
          in (json['fields'] as Map<String, Object?>? ?? const {}).entries)
        key: _decode(value),
    },
    updateTime: json['updateTime']! as String,
  );

  static Map<String, dynamic> _encode(Object? value) => switch (value) {
    null => {'nullValue': null},
    final bool value => {'booleanValue': value},
    final int value => {'integerValue': '$value'},
    final double value => {'doubleValue': value},
    final String value => {'stringValue': value},
    final List<Object?> list => {
      'arrayValue': {
        'values': [for (final item in list) _encode(item)],
      },
    },
    final Map<String, Object?> map => {
      'mapValue': {
        'fields': {
          for (final MapEntry(:key, :value) in map.entries) key: _encode(value),
        },
      },
    },
    _ => throw ArgumentError('Cannot store ${value.runtimeType}.'),
  };

  static Object? _decode(Object? raw) => switch (raw) {
    {'integerValue': final String value} => int.parse(value),
    {'doubleValue': final num value} => value.toDouble(),
    {'booleanValue': final bool value} => value,
    {'stringValue': final String value} => value,
    {'timestampValue': final String value} => value,
    {'arrayValue': final Map<String, Object?> array} => [
      for (final item in array['values'] as List<Object?>? ?? const [])
        _decode(item),
    ],
    {'mapValue': final Map<String, Object?> map} => {
      for (final MapEntry(:key, :value)
          in (map['fields'] as Map<String, Object?>? ?? const {}).entries)
        key: _decode(value),
    },
    _ => null,
  };
}
