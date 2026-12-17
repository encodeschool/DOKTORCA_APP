import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/core/api_client.dart';

void main() {
  test('normalizes formatted international phone numbers', () {
    expect(normalizePhoneNumber('+998 (90) 123-45-67'), '+998901234567');
  });

  test('adds a plus to a country code entered without one', () {
    expect(normalizePhoneNumber('998901234567'), '+998901234567');
  });

  test('converts an international 00 prefix to a plus', () {
    expect(normalizePhoneNumber('00998901234567'), '+998901234567');
  });

  test('does not silently remove invalid characters', () {
    expect(normalizePhoneNumber('abc+998901234567'), '+abc+998901234567');
  });
}
