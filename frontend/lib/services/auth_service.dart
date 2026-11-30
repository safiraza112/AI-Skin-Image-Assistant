import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../state/app_state.dart';
import 'database_service.dart';
import 'settings_service.dart';

/// Local (offline) account system: users live in SQLite, passwords are
/// stored as salted SHA-256 hashes (never plain text).
class AuthService {
  AuthService._();

  static String _hash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static String _newSalt() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  /// Returns null on success, otherwise an error message.
  static Future<String?> signUp({required String name, required String email, required String password}) async {
    final mail = email.trim().toLowerCase();
    try {
      if (await DatabaseService.instance.findUserByEmail(mail) != null) {
        return 'An account with this email already exists.';
      }
      final salt = _newSalt();
      final id = await DatabaseService.instance.insertUser({
        'name': name.trim(),
        'email': mail,
        'salt': salt,
        'password_hash': _hash(password, salt),
        'created_at': DateTime.now().toIso8601String(),
      });
      await SettingsService.setSession(id: id, name: name.trim(), email: mail);
      AppState.instance.historyChanged();
      return null;
    } catch (_) {
      return 'Could not create account. Please try again.';
    }
  }

  static Future<String?> login({required String email, required String password}) async {
    final mail = email.trim().toLowerCase();
    try {
      final row = await DatabaseService.instance.findUserByEmail(mail);
      if (row == null || _hash(password, row['salt'] as String) != row['password_hash']) {
        return 'Incorrect email or password.';
      }
      await SettingsService.setSession(id: row['id'] as int, name: row['name'] as String, email: mail);
      AppState.instance.historyChanged();
      return null;
    } catch (_) {
      return 'Could not log in. Please try again.';
    }
  }

  static Future<void> logout() async {
    await SettingsService.clearSession();
    AppState.instance.goTab(AppState.tabHome);
    AppState.instance.historyChanged();
  }
}
