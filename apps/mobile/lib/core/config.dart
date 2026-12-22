/// Build-time configuration. Override with:
///   flutter run --dart-define=API_URL=http://10.0.2.2:8080/api/v1 for prod = https://api-doktorcha.encode.uz/api/v1
class AppConfig {
  static const apiUrl = String.fromEnvironment('API_URL',
      defaultValue: 'http://localhost:8080/api/v1');
  // Local emergency number dialled by the Emergency screen. Change for your country.
  static const emergencyNumber =
      String.fromEnvironment('EMERGENCY_NUMBER', defaultValue: '103');
  // Fallback centre (Tashkent) used when location permission is denied.
  static const fallbackLat = 41.3111;
  static const fallbackLon = 69.2797;
}
