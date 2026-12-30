import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/features/health/salomat_ble_protocol.dart';

void main() {
  test('keeps one-byte physical SOS events as non-test events', () {
    expect(
      SalomatSosEvent.decode([1]),
      isA<SalomatSosEvent>()
          .having((event) => event.active, 'active', isTrue)
          .having((event) => event.isTest, 'isTest', isFalse),
    );
  });

  test('recognizes marked SOS test activation and reset events', () {
    final active = SalomatSosEvent.decode([1, 1]);
    final inactive = SalomatSosEvent.decode([0, 1]);

    expect(active.active, isTrue);
    expect(active.isTest, isTrue);
    expect(inactive.active, isFalse);
    expect(inactive.isTest, isTrue);
  });
}
