import 'package:flutter_test/flutter_test.dart';
import 'package:guida/domain/place.dart';
import 'package:guida/domain/place_search.dart';

import '../support.dart';

Place _place(String name, {List<String> aliases = const []}) => Place(
  id: name,
  name: name,
  building: const Building(id: 'b', name: 'Block A'),
  department: 'Physics',
  faculty: 'Science',
  aliases: aliases,
);

void main() {
  final search = PlaceSearch(campusData.catalogue.places);
  List<String> names(String query) => [for (final p in search(query)) p.name];

  test('finds a place by the start of its name', () {
    expect(names('eng').first, contains('Engineering'));
  });

  test('finds a place by another name', () {
    final found = PlaceSearch([
      _place('Engineering Lecture Theatre', aliases: ['ELT']),
      _place('Library'),
    ])('elt');
    expect(found.single.name, 'Engineering Lecture Theatre');
  });

  test('ranks a name above a department or building', () {
    final found = PlaceSearch([_place('Main office'), _place('Physics lab')]);
    expect(found('physics').first.name, 'Physics lab');
    expect(found('physics'), hasLength(2));
  });

  test('every word must match', () {
    expect(names('engineering zebra'), isEmpty);
  });

  test('allows one slip, only when nothing matches exactly', () {
    final found = PlaceSearch([_place('Library'), _place('Librarian desk')]);
    expect(found('libary').map((p) => p.name), contains('Library'));
    expect(found('library').map((p) => p.name), ['Library']);
  });

  test('ignores tone marks, however they are typed', () {
    final found = PlaceSearch([_place('Ọbafemi Hall')]);
    for (final query in ['obafemi', 'Ọbafemi', 'O\u0323bafemi']) {
      expect(found(query), hasLength(1), reason: query);
    }
  });

  test('empty and symbol-only queries find nothing', () {
    expect(names('  '), isEmpty);
    expect(names('?!'), isEmpty);
  });

  test('one slip means one added, missing, wrong or swapped letter', () {
    expect(isOneSlipApart('hall', 'halls'), isTrue);
    expect(isOneSlipApart('hlal', 'hall'), isTrue);
    expect(isOneSlipApart('hull', 'hall'), isTrue);
    expect(isOneSlipApart('ahll', 'halt'), isFalse);
    expect(isOneSlipApart('hall', 'ball park'), isFalse);
  });
}
