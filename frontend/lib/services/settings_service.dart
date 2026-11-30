import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent app settings (SharedPreferences) with safe in-memory fallbacks.
class SettingsService {
  SettingsService._();

  /// Android emulator -> host PC. On a real phone use your PC's Wi-Fi IP.
  static const String defaultBaseUrl = 'http://10.0.2.2:8000';

  static const String _kBaseUrl = 'api_base_url';
  static const String _kDisclaimer = 'disclaimer_accepted';
  static const String _kKeepImages = 'keep_images_on_device';
  static const String _kStripMetadata = 'strip_image_metadata';
  static const String _kUseOnDevice = 'use_on_device_ai';

  static SharedPreferences? _prefs;
  static final Map<String, Object> _memory = {};

  static Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('SharedPreferences unavailable, using memory only: $e');
      _prefs = null;
    }
  }

  static String _getString(String key, String fallback) {
    try {
      return _prefs?.getString(key) ?? (_memory[key] as String?) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static bool _getBool(String key, bool fallback) {
    try {
      return _prefs?.getBool(key) ?? (_memory[key] as bool?) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> _setString(String key, String value) async {
    _memory[key] = value;
    try {
      await _prefs?.setString(key, value);
    } catch (e) {
      debugPrint('Failed to persist $key: $e');
    }
  }

  static Future<void> _setBool(String key, bool value) async {
    _memory[key] = value;
    try {
      await _prefs?.setBool(key, value);
    } catch (e) {
      debugPrint('Failed to persist $key: $e');
    }
  }

  static String get baseUrl => _getString(_kBaseUrl, defaultBaseUrl);
  static Future<void> setBaseUrl(String value) => _setString(_kBaseUrl, value);

  static bool get disclaimerAccepted => _getBool(_kDisclaimer, false);
  static Future<void> setDisclaimerAccepted(bool value) => _setBool(_kDisclaimer, value);

  static bool get keepImages => _getBool(_kKeepImages, true);
  static Future<void> setKeepImages(bool value) => _setBool(_kKeepImages, value);

  /// true = run the TFLite model on the phone (free, offline). false = use FastAPI server.
  static bool get useOnDevice => _getBool(_kUseOnDevice, true);
  static Future<void> setUseOnDevice(bool value) => _setBool(_kUseOnDevice, value);

  // ---- Logged-in user session ----
  static const String _kUserId = 'session_user_id';
  static const String _kUserName = 'session_user_name';
  static const String _kUserEmail = 'session_user_email';

  static int get userId => int.tryParse(_getString(_kUserId, '')) ?? 0;
  static String get userName => _getString(_kUserName, '');
  static String get userEmail => _getString(_kUserEmail, '');
  static bool get isLoggedIn => userId > 0;

  static Future<void> setSession({required int id, required String name, required String email}) async {
    await _setString(_kUserId, id.toString());
    await _setString(_kUserName, name);
    await _setString(_kUserEmail, email);
  }

  static Future<void> clearSession() async {
    await _setString(_kUserId, '');
    await _setString(_kUserName, '');
    await _setString(_kUserEmail, '');
  }

  static bool get stripMetadata => _getBool(_kStripMetadata, true);
  static Future<void> setStripMetadata(bool value) => _setBool(_kStripMetadata, value);

  /// Cleans user input like " 192.168.1.5:8000/ " -> "http://192.168.1.5:8000".
  /// Returns null if the value is not a valid http(s) URL.
  static String? normalizeBaseUrl(String input) {
    var value = input.trim();
    if (value.isEmpty) return null;
    final lower = value.toLowerCase();
    if (lower.contains('://') && !lower.startsWith('http://') && !lower.startsWith('https://')) {
      return null; // e.g. ftp://... is not allowed
    }
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      value = 'http://$value';
    }
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    if (value.endsWith('/predict')) {
      value = value.substring(0, value.length - '/predict'.length);
    }
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return value;
  }
}
