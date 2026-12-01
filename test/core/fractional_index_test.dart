import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/ordering/fractional_index.dart';

void main() {
  group('FractionalIndex', () {
    test('initial() returns midpoint key', () {
      final first = FractionalIndex.initial();
      expect(first, 'V');
      expect(FractionalIndex.isValidKey(first), isTrue);
      expect(first.endsWith('0'), isFalse);
    });

    test('between(null, null) equals initial', () {
      expect(FractionalIndex.between(null, null), FractionalIndex.initial());
    });

    test('supports 500 consecutive prepends without breaking order', () {
      final keys = <String>[FractionalIndex.initial()];
      for (var i = 0; i < 500; i++) {
        final k = FractionalIndex.before(keys.first);
        expect(FractionalIndex.isValidKey(k), isTrue);
        expect(k.endsWith('0'), isFalse);
        expect(k.compareTo(keys.first) < 0, isTrue);
        keys.insert(0, k);
      }

      for (var i = 0; i < keys.length - 1; i++) {
        expect(keys[i].compareTo(keys[i + 1]) < 0, isTrue);
      }
    });

    test('supports 500 consecutive appends without breaking order', () {
      final keys = <String>[FractionalIndex.initial()];
      for (var i = 0; i < 500; i++) {
        final k = FractionalIndex.after(keys.last);
        expect(FractionalIndex.isValidKey(k), isTrue);
        expect(k.endsWith('0'), isFalse);
        expect(keys.last.compareTo(k) < 0, isTrue);
        keys.add(k);
      }

      for (var i = 0; i < keys.length - 1; i++) {
        expect(keys[i].compareTo(keys[i + 1]) < 0, isTrue);
      }
    });

    test('supports 200 alternating bisections between tight neighbors', () {
      var left = 'A';
      var right = 'B';
      for (var i = 0; i < 200; i++) {
        final mid = FractionalIndex.between(left, right);
        expect(FractionalIndex.isValidKey(mid), isTrue);
        expect(mid.endsWith('0'), isFalse);
        expect(left.compareTo(mid) < 0, isTrue);
        expect(mid.compareTo(right) < 0, isTrue);
        if (i.isEven) {
          left = mid;
        } else {
          right = mid;
        }
      }
    });

    test('handles prefix and adjacent character edge cases', () {
      final cases = <(String, String)>[
        ('A', 'A1'),
        ('A', 'A2'),
        ('A', 'AB'),
        ('Az', 'B'),
        ('Azz', 'B'),
        ('01', '02'),
        ('A', 'A01'),
      ];
      for (final (prev, next) in cases) {
        final mid = FractionalIndex.between(prev, next);
        expect(mid.compareTo(prev) > 0, isTrue, reason: '$prev < $mid < $next');
        expect(mid.compareTo(next) < 0, isTrue, reason: '$prev < $mid < $next');
        expect(mid.endsWith('0'), isFalse);
      }
    });

    test('generateN creates strictly increasing keys', () {
      final keys = FractionalIndex.generateN(15);
      expect(keys.length, 15);
      for (var i = 0; i < keys.length - 1; i++) {
        expect(keys[i].compareTo(keys[i + 1]) < 0, isTrue);
      }

      final bounded = FractionalIndex.generateN(5, prev: 'B', next: 'D');
      expect(bounded.first.compareTo('B') > 0, isTrue);
      expect(bounded.last.compareTo('D') < 0, isTrue);
      for (var i = 0; i < bounded.length - 1; i++) {
        expect(bounded[i].compareTo(bounded[i + 1]) < 0, isTrue);
      }
    });

    test('throws on invalid ordering or impossible gap', () {
      expect(() => FractionalIndex.between('B', 'A'), throwsArgumentError);
      expect(() => FractionalIndex.between('A', 'A'), throwsArgumentError);
      expect(() => FractionalIndex.between('A', 'A0'), throwsArgumentError);
      expect(() => FractionalIndex.between('A!', 'B'), throwsArgumentError);
      expect(() => FractionalIndex.before('0'), throwsArgumentError);
    });
  });
}
