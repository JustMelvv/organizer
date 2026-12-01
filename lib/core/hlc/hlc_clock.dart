/// Parsed Hybrid Logical Clock timestamp:
/// `<13-digit-epoch-ms>-<4-digit-hex-counter>-<deviceId>`.
class HlcTimestamp implements Comparable<HlcTimestamp> {
  final int epochMs;
  final int counter;
  final String deviceId;

  static final RegExp _epochPattern = RegExp(r'^\d{13}$');
  static final RegExp _counterPattern = RegExp(r'^[0-9a-fA-F]{4}$');

  HlcTimestamp({
    required this.epochMs,
    required this.counter,
    required this.deviceId,
  }) {
    if (epochMs < 0 || epochMs > 9999999999999) {
      throw ArgumentError.value(
        epochMs,
        'epochMs',
        'Must be a non-negative 13-digit millisecond timestamp',
      );
    }
    if (counter < 0 || counter > 0xFFFF) {
      throw ArgumentError.value(
        counter,
        'counter',
        'Must fit in 16-bit unsigned range (0..65535)',
      );
    }
    if (deviceId.isEmpty || deviceId.trim() != deviceId) {
      throw ArgumentError.value(
        deviceId,
        'deviceId',
        'Device ID must be non-empty without surrounding whitespace',
      );
    }
  }

  /// Parses `<13-digit-epoch-ms>-<4-digit-hex-counter>-<deviceId>`.
  ///
  /// Only the first two hyphens are split so hyphenated device IDs such as
  /// `win-a1b2c3` are preserved intact.
  factory HlcTimestamp.parse(String raw) {
    final firstDash = raw.indexOf('-');
    if (firstDash < 0) {
      throw FormatException('Invalid HLC timestamp: "$raw"');
    }
    final secondDash = raw.indexOf('-', firstDash + 1);
    if (secondDash < 0) {
      throw FormatException('Invalid HLC timestamp: "$raw"');
    }

    final epochPart = raw.substring(0, firstDash);
    final counterPart = raw.substring(firstDash + 1, secondDash);
    final devicePart = raw.substring(secondDash + 1);

    if (!_epochPattern.hasMatch(epochPart)) {
      throw FormatException('Invalid HLC epoch part in "$raw"');
    }
    if (!_counterPattern.hasMatch(counterPart)) {
      throw FormatException('Invalid HLC counter part in "$raw"');
    }
    if (devicePart.isEmpty || devicePart.trim() != devicePart) {
      throw FormatException('Invalid HLC deviceId part in "$raw"');
    }

    return HlcTimestamp(
      epochMs: int.parse(epochPart),
      counter: int.parse(counterPart, radix: 16),
      deviceId: devicePart,
    );
  }

  static HlcTimestamp? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return HlcTimestamp.parse(raw);
    } on FormatException {
      return null;
    }
  }

  @override
  int compareTo(HlcTimestamp other) {
    final epochCmp = epochMs.compareTo(other.epochMs);
    if (epochCmp != 0) return epochCmp;
    final counterCmp = counter.compareTo(other.counter);
    if (counterCmp != 0) return counterCmp;
    return deviceId.compareTo(other.deviceId);
  }

  bool operator <(HlcTimestamp other) => compareTo(other) < 0;
  bool operator <=(HlcTimestamp other) => compareTo(other) <= 0;
  bool operator >(HlcTimestamp other) => compareTo(other) > 0;
  bool operator >=(HlcTimestamp other) => compareTo(other) >= 0;

  @override
  String toString() {
    final ms = epochMs.toString().padLeft(13, '0');
    final hex = counter.toRadixString(16).padLeft(4, '0');
    return '$ms-$hex-$deviceId';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HlcTimestamp &&
          epochMs == other.epochMs &&
          counter == other.counter &&
          deviceId == other.deviceId;

  @override
  int get hashCode => Object.hash(epochMs, counter, deviceId);
}

/// Monotonic Hybrid Logical Clock for causal ordering across offline devices.
class HlcClock {
  final String deviceId;
  final int Function() _nowMs;
  HlcTimestamp? _last;

  HlcClock({
    required this.deviceId,
    int Function()? nowMs,
    HlcTimestamp? initial,
  })  : _nowMs = nowMs ?? _defaultNowMs,
        _last = initial {
    if (deviceId.isEmpty || deviceId.trim() != deviceId) {
      throw ArgumentError.value(
        deviceId,
        'deviceId',
        'Device ID must be non-empty without surrounding whitespace',
      );
    }
  }

  static int _defaultNowMs() => DateTime.now().millisecondsSinceEpoch;

  /// Latest timestamp emitted or observed by this clock.
  HlcTimestamp? get lastTimestamp => _last;

  /// Generates a new local timestamp strictly greater than any previous one.
  HlcTimestamp now() {
    final physical = _nowMs();
    final prev = _last;
    if (prev == null || physical > prev.epochMs) {
      _last = HlcTimestamp(epochMs: physical, counter: 0, deviceId: deviceId);
      return _last!;
    }

    var nextMs = prev.epochMs;
    var nextCounter = prev.counter + 1;
    if (nextCounter > 0xFFFF) {
      nextMs += 1;
      nextCounter = 0;
    }
    _last = HlcTimestamp(
      epochMs: nextMs,
      counter: nextCounter,
      deviceId: deviceId,
    );
    return _last!;
  }

  /// Advances the local clock upon receiving [remote] from another device.
  ///
  /// Guarantees the returned timestamp is strictly greater than both the
  /// previous local timestamp and [remote].
  HlcTimestamp receive(HlcTimestamp remote) {
    final physical = _nowMs();
    final prev = _last;
    final prevMs = prev?.epochMs ?? 0;

    int nextMs;
    int nextCounter;

    if (physical > prevMs && physical > remote.epochMs) {
      nextMs = physical;
      nextCounter = 0;
    } else if (prev != null && prevMs == remote.epochMs) {
      nextMs = prevMs;
      nextCounter =
          (prev.counter > remote.counter ? prev.counter : remote.counter) + 1;
    } else if (prev != null && prevMs > remote.epochMs) {
      nextMs = prevMs;
      nextCounter = prev.counter + 1;
    } else {
      nextMs = remote.epochMs;
      nextCounter = remote.counter + 1;
    }

    if (nextCounter > 0xFFFF) {
      nextMs += 1;
      nextCounter = 0;
    }

    _last = HlcTimestamp(
      epochMs: nextMs,
      counter: nextCounter,
      deviceId: deviceId,
    );
    return _last!;
  }
}
