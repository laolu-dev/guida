import 'place.dart';

/// Finds places by name, other name, building, department or faculty.
///
/// Every word must match. One typing slip per word is allowed, but close
/// spellings only appear when nothing matches exactly.
class PlaceSearch(Iterable<Place> places) {
  final List<_Entry> _entries = [for (final place in places) _Entry(place)];

  List<Place> call(String query) {
    final words = _words(query);
    if (words.isEmpty) return const [];
    final hits = [for (final entry in _entries) ?entry.match(words)];
    final exact = hits.where((hit) => !hit.loose).toList();
    return ((exact.isEmpty ? hits : exact)..sort(
          (a, b) => switch (b.score.compareTo(a.score)) {
            0 => a.place.name.compareTo(b.place.name),
            final order => order,
          },
        ))
        .map((hit) => hit.place)
        .toList();
  }
}

typedef _Hit = ({Place place, int score, bool loose});

class _Entry(final Place place) {
  final List<String> _names = _words([place.name, ...place.aliases].join(' '));
  final List<String> _others = _words(
    '${place.building.name} ${place.department} ${place.faculty}',
  );

  _Hit? match(List<String> query) {
    var score = 0;
    var loose = false;
    for (final word in query) {
      if (_names.any((name) => name.startsWith(word))) {
        score += 3;
      } else if (_others.any((other) => other.startsWith(word))) {
        score += 2;
      } else if (word.length > 2 &&
          _names
              .followedBy(_others)
              .any((other) => isOneSlipApart(word, other))) {
        score += 1;
        loose = true;
      } else {
        return null;
      }
    }
    return (place: place, score: score, loose: loose);
  }
}

const _plain = {
  'à': 'a', 'á': 'a', 'è': 'e', 'é': 'e', 'ẹ': 'e', 'ì': 'i', 'í': 'i', //
  'ò': 'o',
  'ó': 'o',
  'ọ': 'o',
  'ù': 'u',
  'ú': 'u',
  'ṣ': 's',
  'ń': 'n',
  'ǹ': 'n',
};

/// Lower-case words without tone marks, so "Ọba" and "oba" match.
List<String> _words(String text) {
  final plain = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    if (rune >= 0x300 && rune <= 0x36f) continue;
    final letter = String.fromCharCode(rune);
    plain.write(_plain[letter] ?? letter);
  }
  return plain
      .toString()
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((word) => word.isNotEmpty)
      .toList();
}

/// Whether one added, missing, wrong or swapped letter separates two words.
bool isOneSlipApart(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  String from(String text, int start) =>
      start >= text.length ? '' : text.substring(start);
  if (from(a, i) == from(b, i)) return true;
  return from(a, i + 1) == from(b, i + 1) ||
      from(a, i + 1) == from(b, i) ||
      from(a, i) == from(b, i + 1) ||
      (i + 1 < a.length &&
          i + 1 < b.length &&
          a[i] == b[i + 1] &&
          a[i + 1] == b[i] &&
          from(a, i + 2) == from(b, i + 2));
}
