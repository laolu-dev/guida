import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:guida/domain/catalogue_parser.dart';
import 'package:guida/domain/place.dart';

import '../support.dart';

Map<String, Object?> _json({
  Object? lat = 6.517,
  Object? steps = const [
    {'text': 'Walk on', 'turn': 'straight', 'metres': 20},
  ],
  String buildingId = 'b',
  List<String> ids = const ['p'],
}) => {
  'schema': 1,
  'version': 3,
  'publishedAt': '2026-12-18',
  'buildings': [
    {'id': 'b', 'name': 'Block', 'lat': lat, 'lng': lat == null ? null : 3.39},
  ],
  'departments': [
    {
      'id': 'd',
      'name': 'Physics',
      'faculty': 'Science',
      'places': [
        for (final id in ids)
          {
            'id': id,
            'name': 'Lab',
            'buildingId': buildingId,
            'routes': [
              {
                'id': 'r',
                'from': {'label': 'Gate', 'lat': null, 'lng': null},
                'steps': steps,
              },
            ],
          },
      ],
    },
  ],
};

void main() {
  Catalogue parse(Object? json) => CatalogueParser().parse(json);
  Matcher failsWith(String text) => throwsA(
    isA<CatalogueFormatException>().having((e) => '$e', 'text', contains(text)),
  );

  test('reads a place with its building and route', () {
    final place = parse(_json()).placeById('p')!;
    expect(place.position, (lat: 6.517, lng: 3.39));
    expect(place.routes.single.steps.single.turn, Turn.straight);
    expect(place.routes.single.from.position, isNull);
  });

  test('keeps the text of a turn it does not know', () {
    final place = parse(
      _json(
        steps: [
          {'text': 'Take the lift', 'turn': 'lift'},
        ],
      ),
    ).placeById('p')!;
    final step = place.routes.single.steps.single;
    expect((step.text, step.turn), ('Take the lift', null));
  });

  test('refuses content that would mislead people', () {
    expect(() => parse(_json(lat: 51.5)), failsWith('outside the campus'));
    expect(() => parse(_json(buildingId: 'x')), failsWith('unknown building'));
    expect(() => parse(_json(ids: ['p', 'p'])), failsWith('repeated'));
    expect(() => parse(_json(steps: const <Object?>[])), failsWith('no steps'));
    for (final id in ['Main Hall', 'a/b', 'a' * 81, 'a\n']) {
      expect(() => parse(_json(ids: [id])), failsWith('lowercase letters'));
    }
    expect(() => parse(_json(ids: [])), failsWith('no places'));
    expect(
      () => parse(
        _json(
          steps: [
            {'text': ' '},
          ],
        ),
      ),
      failsWith('has no text'),
    );
  });

  test('refuses another schema or a broken file', () {
    expect(() => parse({..._json(), 'schema': 2}), failsWith('schema 1'));
    expect(() => parse(null), failsWith('schema 1'));
  });

  test('the built-in copy matches content/', () {
    expect(
      readJson('assets/data/catalogue.json'),
      readJson('content/catalogue.json'),
      reason: 'Copy content/catalogue.json to assets/data/ after editing it.',
    );
    expect(campusData.catalogue.places, isNotEmpty);
  });

  test('every photo in the content exists', () {
    final text = jsonEncode(readJson('content/catalogue.json'));
    for (final match in RegExp('"photo":"([^"]+)"').allMatches(text)) {
      expect(File(match[1]!).existsSync(), isTrue, reason: match[1]);
    }
  });

  test('every place with a position is on the campus map', () {
    for (final place in campusData.catalogue.places) {
      if (place.position case final position?) {
        expect(campusData.map.contains(position), isTrue, reason: place.name);
      }
    }
  });
}
