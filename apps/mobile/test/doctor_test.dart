import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/features/doctors/doctor.dart';
import 'package:salomat/localization/strings.dart';

void main() {
  test('Doctor.fromJson parses backend payload', () {
    final d = Doctor.fromJson({
      'id': 1, 'fullName': 'Dr. Karimov', 'specialization': 'Pediatrics', 'clinicName': 'MedCenter',
      'rating': 4.9, 'consultationPrice': 150000, 'latitude': 41.31, 'longitude': 69.28, 'distanceKm': 0.8,
    });
    expect(d.fullName, 'Dr. Karimov');
    expect(d.distanceKm, 0.8);
  });

  test('Strings switch language at runtime and fall back to English', () {
    Strings.language.value = 'ru';
    expect(Strings.t('home'), 'Главная');
    Strings.language.value = 'en';
    expect(Strings.t('unknown_key_xyz'), 'unknown_key_xyz');
  });
}
