/// Base-62 lexicographical fractional indexing for conflict-free drag-and-drop
/// ordering across devices.
///
/// Alphabet order matches ASCII (`0-9 < A-Z < a-z`), so standard SQLite `ORDER BY`
/// sorting on `sort_order TEXT` matches Dart string comparison.
/// Generated keys never end with `'0'` so there is always room to insert before.
abstract final class FractionalIndex {
  static const String alphabet =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
  static const int _base = 62;
  static final int _mid = _base ~/ 2; // 'V' (index 31)

  /// Default midpoint key for the very first item in an empty list.
  static String initial() => alphabet[_mid];

  /// Returns `true` if [key] is non-empty and consists strictly of base-62 chars.
  static bool isValidKey(String key) {
    if (key.isEmpty) return false;
    for (var i = 0; i < key.length; i++) {
      if (_indexOfCodeUnit(key.codeUnitAt(i)) < 0) {
        return false;
      }
    }
    return true;
  }

  /// Generates a key strictly ordered between [prev] and [next] (`prev < key < next`).
  static String between(String? prev, String? next) {
    if (prev != null && !isValidKey(prev)) {
      throw ArgumentError.value(prev, 'prev', 'Invalid fractional index key');
    }
    if (next != null && !isValidKey(next)) {
      throw ArgumentError.value(next, 'next', 'Invalid fractional index key');
    }

    if (prev == null && next == null) {
      return initial();
    }
    if (prev == null) {
      return before(next!);
    }
    if (next == null) {
      return after(prev);
    }

    if (prev.compareTo(next) >= 0) {
      throw ArgumentError(
        'Cannot generate key: prev ("$prev") must be strictly less than next ("$next")',
      );
    }
    if (next.startsWith(prev) &&
        next.substring(prev.length).replaceAll('0', '').isEmpty) {
      throw ArgumentError(
        'No fractional key exists between "$prev" and "$next"',
      );
    }

    final buffer = StringBuffer();
    var i = 0;
    while (true) {
      final da = i < prev.length ? _digitAt(prev, i) : 0;
      final db = i < next.length ? _digitAt(next, i) : _base;

      if (da == db) {
        buffer.write(alphabet[da]);
        i++;
        continue;
      }

      if (db - da > 1) {
        final mid = (da + db) ~/ 2;
        buffer.write(alphabet[mid]);
        final candidate = buffer.toString();
        if (candidate.compareTo(prev) > 0 && candidate.compareTo(next) < 0) {
          return candidate;
        }
      }

      // Adjacent digits at position i: keep prev's digit when within prev,
      // otherwise pick 0 and extend until we find a gap against _base.
      if (i < prev.length) {
        buffer.write(alphabet[da]);
        i++;
        // Remaining suffix only needs to be strictly > prev's remaining suffix
        // while staying < next (which is already > prev[0..i] + anything).
        while (true) {
          final tailDigit = i < prev.length ? _digitAt(prev, i) : 0;
          if (tailDigit < _base - 1) {
            final mid = (tailDigit + _base) ~/ 2;
            buffer.write(alphabet[mid]);
            final result = buffer.toString();
            if (result.compareTo(prev) > 0 && result.compareTo(next) < 0) {
              return result;
            }
          }
          buffer.write(alphabet[tailDigit]);
          i++;
        }
      } else {
        // prev ended before i, and next[i] == 1 ('1' - 0 == 1):
        // next == prev + '1' + ...; appending '0' reaches the edge,
        // wait: if next == prev + '0' (invalid trailing zero) there is no key!
        if (db == 0) {
          throw ArgumentError(
            'No fractional key exists between "$prev" and "$next"',
          );
        }
        buffer.write(alphabet[0]);
        i++;
      }
    }
  }

  /// Generates a key strictly less than [next].
  static String before(String next) {
    if (!isValidKey(next)) {
      throw ArgumentError.value(next, 'next', 'Invalid fractional index key');
    }

    final buffer = StringBuffer();
    for (var i = 0; i < next.length; i++) {
      final d = _digitAt(next, i);
      if (d > 1) {
        buffer.write(alphabet[d ~/ 2]);
        return buffer.toString();
      }
      if (d == 1) {
        buffer.write(alphabet[0]);
        buffer.write(alphabet[_mid]);
        return buffer.toString();
      }
      // d == 0
      buffer.write(alphabet[0]);
    }
    throw ArgumentError('Cannot generate key before all-zero key "$next"');
  }

  /// Generates a key strictly greater than [prev].
  static String after(String prev) {
    if (!isValidKey(prev)) {
      throw ArgumentError.value(prev, 'prev', 'Invalid fractional index key');
    }

    final buffer = StringBuffer();
    for (var i = 0; i < prev.length; i++) {
      final d = _digitAt(prev, i);
      if (d < _base - 1) {
        final mid = (d + _base) ~/ 2;
        buffer.write(alphabet[mid]);
        return buffer.toString();
      }
      buffer.write(alphabet[d]);
    }
    buffer.write(alphabet[_mid]);
    return buffer.toString();
  }

  /// Generates [count] evenly spaced keys strictly between [prev] and [next].
  static List<String> generateN(int count, {String? prev, String? next}) {
    if (count < 0) {
      throw ArgumentError.value(count, 'count', 'Count must be non-negative');
    }
    if (count == 0) return const <String>[];
    if (count == 1) return <String>[between(prev, next)];

    final result = <String>[];
    void fill(int start, int end, String? left, String? right) {
      if (start > end) return;
      final midIdx = (start + end) ~/ 2;
      final midKey = between(left, right);
      result[midIdx] = midKey;
      fill(start, midIdx - 1, left, midKey);
      fill(midIdx + 1, end, midKey, right);
    }

    result.addAll(List<String>.filled(count, ''));
    fill(0, count - 1, prev, next);
    return result;
  }

  static int _digitAt(String s, int index) {
    final idx = _indexOfCodeUnit(s.codeUnitAt(index));
    if (idx < 0) {
      throw ArgumentError.value(s, 'key', 'Invalid character in key');
    }
    return idx;
  }

  static int _indexOfCodeUnit(int code) {
    if (code >= 48 && code <= 57) return code - 48; // 0-9 -> 0..9
    if (code >= 65 && code <= 90) return code - 65 + 10; // A-Z -> 10..35
    if (code >= 97 && code <= 122) return code - 97 + 36; // a-z -> 36..61
    return -1;
  }
}
