import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/hlc/hlc_clock.dart';

void main() {
  group('HlcTimestamp parsing & comparison', () {
    test('parses and formats timestamp with hyphenated deviceId', () {
      const raw = '1764142891000-001f-win-a1b2c3';
      final ts = HlcTimestamp.parse(raw);
      expect(ts.epochMs, 1764142891000);
      expect(ts.counter, 0x001f);
      expect(ts.deviceId, 'win-a1b2c3');
      expect(ts.toString(), raw);
    });

    test('normalizes uppercase hex counter to lowercase', () {
      final ts = HlcTimestamp.parse('1764142891000-00AF-and-1');
      expect(ts.toString(), '1764142891000-00af-and-1');
    });

    test('rejects malformed timestamps', () {
      expect(() => HlcTimestamp.parse('invalid'), throwsFormatException);
      expect(() => HlcTimestamp.parse('123-0001-win'), throwsFormatException);
      expect(
        () => HlcTimestamp.parse('1764142891000-ZZZZ-win'),
        throwsFormatException,
      );
      expect(
        () => HlcTimestamp.parse('1764142891000-0001-'),
        throwsFormatException,
      );
      expect(HlcTimestamp.tryParse(null), isNull);
      expect(HlcTimestamp.tryParse('bad'), isNull);
    });

    test('compareTo matches lexicographical string ordering', () {
      final a = HlcTimestamp.parse('1764142891000-0000-and-1');
      final b = HlcTimestamp.parse('1764142891000-0001-and-1');
      final c = HlcTimestamp.parse('1764142891000-0001-win-1');
      final d = HlcTimestamp.parse('1764142891001-0000-and-1');

      expect(a < b, isTrue);
      expect(b < c, isTrue);
      expect(c < d, isTrue);
      expect(a.toString().compareTo(b.toString()) < 0, isTrue);
      expect(b.toString().compareTo(c.toString()) < 0, isTrue);
      expect(c.toString().compareTo(d.toString()) < 0, isTrue);
    });
  });

  group('HlcClock monotonicity & receive', () {
    test('now() stays strictly monotonic when physical clock is frozen or moves backward', () {
      var time = 1764142891000;
      final clock = HlcClock(deviceId: 'win-a1b2c3', nowMs: () => time);

      final t1 = clock.now();
      expect(t1.toString(), '1764142891000-0000-win-a1b2c3');

      final t2 = clock.now();
      expect(t2.toString(), '1764142891000-0001-win-a1b2c3');
      expect(t2 > t1, isTrue);

      // Physical clock jumps backward by 10 seconds
      time -= 10000;
      final t3 = clock.now();
      expect(t3.epochMs, 1764142891000);
      expect(t3.counter, 2);
      expect(t3 > t2, isTrue);

      // Physical clock catches up ahead
      time = 1764142892000;
      final t4 = clock.now();
      expect(t4.toString(), '1764142892000-0000-win-a1b2c3');
      expect(t4 > t3, isTrue);
    });

    test('now() rolls over counter at 0xFFFF into epochMs + 1', () {
      final initial = HlcTimestamp(
        epochMs: 1764142891000,
        counter: 0xFFFF,
        deviceId: 'win-1',
      );
      final clock = HlcClock(
        deviceId: 'win-1',
        nowMs: () => 1764142891000,
        initial: initial,
      );

      final next = clock.now();
      expect(next.epochMs, 1764142891001);
      expect(next.counter, 0);
      expect(next > initial, isTrue);
    });

    test('receive() advances past both local and ahead remote timestamp', () {
      var time = 1764142891000;
      final clock = HlcClock(deviceId: 'win-1', nowMs: () => time);
      final local1 = clock.now();

      // Remote device clock is 5 seconds ahead
      final aheadRemote = HlcTimestamp.parse('1764142896000-0003-and-2');
      final afterReceive = clock.receive(aheadRemote);
      expect(afterReceive.epochMs, 1764142896000);
      expect(afterReceive.counter, 4);
      expect(afterReceive.deviceId, 'win-1');
      expect(afterReceive > local1, isTrue);
      expect(afterReceive > aheadRemote, isTrue);

      // Remote timestamp at exact same epochMs as local
      final sameEpochRemote = HlcTimestamp.parse('1764142896000-000a-and-2');
      final afterSame = clock.receive(sameEpochRemote);
      expect(afterSame.epochMs, 1764142896000);
      expect(afterSame.counter, 0x000b);
      expect(afterSame > sameEpochRemote, isTrue);

      // Physical time moves far ahead of everything
      time = 1764142999000;
      final behindRemote = HlcTimestamp.parse('1764142896000-0099-and-2');
      final afterPhysical = clock.receive(behindRemote);
      expect(afterPhysical.epochMs, 1764142999000);
      expect(afterPhysical.counter, 0);
    });
  });
}
