import 'package:shared_preferences/shared_preferences.dart';

/// Stores the login tokens on the device.
/// For stronger protection of tokens, replace SharedPreferences with flutter_secure_storage.
class Session {
  static const _access = 'accessToken';
  static const _refresh = 'refreshToken';

  static Future<String?> accessToken() async =>
      (await SharedPreferences.getInstance()).getString(_access);
  static Future<String?> refreshToken() async =>
      (await SharedPreferences.getInstance()).getString(_refresh);

  static Future<void> save(String access, String refresh) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_access, access);
    await prefs.setString(_refresh, refresh);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_access);
    await prefs.remove(_refresh);
  }
}
