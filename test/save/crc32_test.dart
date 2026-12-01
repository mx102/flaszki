import 'dart:convert';

import 'package:flaszki/src/save/crc32.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CRC-32 matches known test vectors', () {
    expect(crc32(const []), 0x00000000);
    expect(crc32(ascii.encode('a')), 0xe8b7be43);
    expect(crc32(ascii.encode('123456789')), 0xcbf43926);
    expect(
      crc32(ascii.encode('The quick brown fox jumps over the lazy dog')),
      0x414fa339,
    );
  });

  test('crc32Hex: UTF-8 of the string, 8 lowercase hex digits', () {
    expect(crc32Hex('123456789'), 'cbf43926');
    expect(crc32Hex(''), '00000000');
  });
}
