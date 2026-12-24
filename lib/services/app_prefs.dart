import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../router/md5.dart';

/// Persistent local storage for app password, friendly device names,
/// and hidden router connection settings.
class AppPrefs {
  static const _kAppPassHash = 'app_pass_hash';
  static const _kDeviceNames = 'device_names_json';
  static const _kRouterHost = 'router_host';
  static const _kRouterUser = 'router_user';
  static const _kRouterPass = 'router_pass';

  /// Default app lock password when first installed: "1234"
  static const defaultAppPassword = '1234';

  final SharedPreferences _prefs;

  AppPrefs(this._prefs);

  static Future<AppPrefs> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppPrefs(prefs);
  }

  // ---------------------- App Password Lock ----------------------

  bool verifyAppPassword(String input) {
    final stored = _prefs.getString(_kAppPassHash) ?? md5Hex(defaultAppPassword);
    return md5Hex(input.trim()) == stored;
  }

  bool get isUsingDefaultPassword => _prefs.getString(_kAppPassHash) == null;

  Future<void> setAppPassword(String newPassword) async {
    await _prefs.setString(_kAppPassHash, md5Hex(newPassword.trim()));
  }

  // ---------------------- Device Nicknames (by MAC) ----------------------

  String _normMac(String mac) => mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();

  Map<String, String> getDeviceNames() {
    final raw = _prefs.getString(_kDeviceNames);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  String? getDeviceName(String mac) {
    final names = getDeviceNames();
    final val = names[_normMac(mac)];
    if (val == null || val.trim().isEmpty) return null;
    return val.trim();
  }

  Future<void> setDeviceName(String mac, String name) async {
    final names = getDeviceNames();
    final key = _normMac(mac);
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      names.remove(key);
    } else {
      names[key] = trimmed;
    }
    await _prefs.setString(_kDeviceNames, jsonEncode(names));
  }

  // ---------------------- Hidden Router Credentials ----------------------

  String get routerHost => _prefs.getString(_kRouterHost) ?? '192.168.1.1';
  String get routerUser => _prefs.getString(_kRouterUser) ?? 'admin';
  String get routerPass => _prefs.getString(_kRouterPass) ?? 'admin';

  Future<void> setRouterConnection({
    required String host,
    required String user,
    required String pass,
  }) async {
    await _prefs.setString(_kRouterHost, host.trim().isEmpty ? '192.168.1.1' : host.trim());
    await _prefs.setString(_kRouterUser, user.trim().isEmpty ? 'admin' : user.trim());
    await _prefs.setString(_kRouterPass, pass.isEmpty ? 'admin' : pass);
  }
}
