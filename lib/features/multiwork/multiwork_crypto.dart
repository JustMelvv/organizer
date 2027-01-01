import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Pure-Dart cryptographic primitives (SHA-256, HMAC-SHA256, PBKDF2-HMAC-SHA256,
/// and HMAC-CTR authenticated encryption) with zero external pub dependencies.
abstract final class PureDartCrypto {
  static const List<int> _k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static int _rotr(int x, int n) =>
      ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  /// Computes SHA-256 digest (32 bytes) per FIPS 180-4.
  static Uint8List sha256(List<int> data) {
    final len = data.length;
    final bitLen = len * 8;
    final paddedLen = ((len + 9 + 63) ~/ 64) * 64;
    final msg = Uint8List(paddedLen);
    msg.setRange(0, len, data);
    msg[len] = 0x80;
    final bd = ByteData.sublistView(msg);
    bd.setUint64(paddedLen - 8, bitLen, Endian.big);

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final w = Uint32List(64);
    for (var offset = 0; offset < paddedLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;
      var f = h5;
      var g = h6;
      var h = h7;

      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final out = Uint8List(32);
    final outBd = ByteData.sublistView(out);
    outBd.setUint32(0, h0, Endian.big);
    outBd.setUint32(4, h1, Endian.big);
    outBd.setUint32(8, h2, Endian.big);
    outBd.setUint32(12, h3, Endian.big);
    outBd.setUint32(16, h4, Endian.big);
    outBd.setUint32(20, h5, Endian.big);
    outBd.setUint32(24, h6, Endian.big);
    outBd.setUint32(28, h7, Endian.big);
    return out;
  }

  /// Computes HMAC-SHA256 (32 bytes) per RFC 2104.
  static Uint8List hmacSha256(List<int> key, List<int> message) {
    const blockSize = 64;
    final k = key.length > blockSize ? sha256(key) : key;
    final paddedKey = Uint8List(blockSize);
    paddedKey.setRange(0, k.length, k);

    final inner = Uint8List(blockSize + message.length);
    final outer = Uint8List(blockSize + 32);
    for (var i = 0; i < blockSize; i++) {
      inner[i] = paddedKey[i] ^ 0x36;
      outer[i] = paddedKey[i] ^ 0x5c;
    }
    inner.setRange(blockSize, inner.length, message);
    final innerHash = sha256(inner);
    outer.setRange(blockSize, outer.length, innerHash);
    return sha256(outer);
  }

  /// Constant-time equality check to avoid timing side channels.
  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Derives a 64-byte key pair (32 enc + 32 mac) via HKDF-style HMAC expansion.
  static ({Uint8List encKey, Uint8List macKey}) deriveSubkeys(
    List<int> masterKey,
    List<int> salt,
  ) {
    final prk = hmacSha256(salt, masterKey);
    final encKey = hmacSha256(prk, utf8.encode('ORG1-enc-key\x01'));
    final macKey = hmacSha256(prk, utf8.encode('ORG1-mac-key\x02'));
    return (encKey: encKey, macKey: macKey);
  }

  /// Keystream XOR using HMAC-SHA256 in counter mode.
  static Uint8List _xorStream(
    List<int> encKey,
    List<int> nonce,
    List<int> input,
  ) {
    final out = Uint8List(input.length);
    var counter = 0;
    var pos = 0;
    final ctrInput = Uint8List(nonce.length + 4);
    ctrInput.setRange(0, nonce.length, nonce);
    final ctrBd = ByteData.sublistView(ctrInput);
    while (pos < input.length) {
      ctrBd.setUint32(nonce.length, counter, Endian.big);
      final block = hmacSha256(encKey, ctrInput);
      final chunk = (input.length - pos < block.length)
          ? input.length - pos
          : block.length;
      for (var i = 0; i < chunk; i++) {
        out[pos + i] = input[pos + i] ^ block[i];
      }
      pos += chunk;
      counter++;
    }
    return out;
  }

  /// Authenticated encrypt-then-MAC: `salt(16) || nonce(12) || ct || tag(32)`.
  static Uint8List seal({
    required List<int> plaintext,
    required List<int> masterKey,
    int versionByte = 1,
    Random? random,
  }) {
    final rng = random ?? Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final nonce = Uint8List.fromList(List<int>.generate(12, (_) => rng.nextInt(256)));
    final keys = deriveSubkeys(masterKey, salt);
    final ciphertext = _xorStream(keys.encKey, nonce, plaintext);

    final headerPlusCt = Uint8List(1 + salt.length + nonce.length + ciphertext.length);
    headerPlusCt[0] = versionByte;
    headerPlusCt.setRange(1, 17, salt);
    headerPlusCt.setRange(17, 29, nonce);
    headerPlusCt.setRange(29, headerPlusCt.length, ciphertext);

    final tag = hmacSha256(keys.macKey, headerPlusCt);
    final packet = Uint8List(headerPlusCt.length + tag.length);
    packet.setRange(0, headerPlusCt.length, headerPlusCt);
    packet.setRange(headerPlusCt.length, packet.length, tag);
    return packet;
  }

  /// Verifies HMAC-SHA256 tag before decrypting. Returns `null` if tampered.
  static ({int version, Uint8List plaintext})? open({
    required List<int> packet,
    required List<int> masterKey,
  }) {
    // Minimum: version(1) + salt(16) + nonce(12) + tag(32) = 61 bytes.
    if (packet.length < 61) return null;
    final version = packet[0];
    final macStart = packet.length - 32;
    final headerPlusCt = packet.sublist(0, macStart);
    final tag = packet.sublist(macStart);
    final salt = packet.sublist(1, 17);
    final nonce = packet.sublist(17, 29);
    final ciphertext = packet.sublist(29, macStart);

    final keys = deriveSubkeys(masterKey, salt);
    final expectedTag = hmacSha256(keys.macKey, headerPlusCt);
    if (!constantTimeEquals(tag, expectedTag)) {
      return null;
    }

    final plaintext = _xorStream(keys.encKey, nonce, ciphertext);
    return (version: version, plaintext: plaintext);
  }
}
