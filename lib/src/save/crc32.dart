import 'dart:convert';

/// CRC-32 (IEEE 802.3, reflected, poly 0xEDB88320) — the zlib/PNG one.
/// Hand-written so the save needs no new dependency (ADR 0005 v1.1).
/// Unsigned 32-bit on every target (VM, AOT, wasm, dart2js).
int crc32(List<int> bytes) {
  var c = 0xffffffff;
  for (final b in bytes) {
    c = _table[(c ^ b) & 0xff] ^ (c >>> 8);
  }
  return (c ^ 0xffffffff) & 0xffffffff;
}

/// [crc32] of [s]'s UTF-8 bytes as 8 lowercase hex digits.
String crc32Hex(String s) =>
    crc32(utf8.encode(s)).toRadixString(16).padLeft(8, '0');

final List<int> _table = List.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 != 0 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  }
  return c;
}, growable: false);
