import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppConfig {
  AppConfig._();

  static const _prefKey = 'barangku_custom_api_url';
  static const _envBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  /// IP Wi-Fi LAN laptop cadangan (otomatis dipakai jika adb reverse terputus).
  static const fallbackLanUrl = 'http://192.168.1.28:3000';

  static String? _savedBaseUrl;
  static String _activeBaseUrl = _envBaseUrl.isNotEmpty ? _envBaseUrl : 'http://127.0.0.1:3000';

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _savedBaseUrl = prefs.getString(_prefKey);
    if (_envBaseUrl.isNotEmpty) {
      _activeBaseUrl = _clean(_envBaseUrl);
    } else if (_savedBaseUrl != null && _savedBaseUrl!.trim().isNotEmpty) {
      _activeBaseUrl = _clean(_savedBaseUrl!);
    } else {
      _activeBaseUrl = 'http://127.0.0.1:3000';
    }
  }

  static String get apiBaseUrl => _activeBaseUrl;

  static String get normalizedBase => _clean(_activeBaseUrl);

  static String? get savedCustomUrl => _savedBaseUrl;

  static void setActiveBaseUrl(String url) {
    _activeBaseUrl = _clean(url);
  }

  static Future<void> saveCustomUrl(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    final cleaned = url == null ? '' : _clean(url);
    if (cleaned.isEmpty) {
      await prefs.remove(_prefKey);
      _savedBaseUrl = null;
      _activeBaseUrl = _envBaseUrl.isNotEmpty ? _clean(_envBaseUrl) : 'http://127.0.0.1:3000';
    } else {
      await prefs.setString(_prefKey, cleaned);
      _savedBaseUrl = cleaned;
      _activeBaseUrl = cleaned;
    }
  }

  /// Daftar kandidat alamat server yang dicoba otomatis saat koneksi gagal.
  static List<String> get candidateUrls {
    final list = <String>[];
    void add(String? u) {
      if (u == null || u.trim().isEmpty) return;
      final c = _clean(u);
      if (!list.contains(c)) list.add(c);
    }

    add(_envBaseUrl);
    add(_savedBaseUrl);
    add(_activeBaseUrl);
    add('http://127.0.0.1:3000');
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      add(fallbackLanUrl);
      add('http://10.0.2.2:3000');
    } else {
      add('http://localhost:3000');
    }
    return list;
  }

  static String _clean(String raw) {
    var s = raw.trim();
    if (s.isNotEmpty && !s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'http://$s';
    }
    return s.endsWith('/') ? s.substring(0, s.length - 1) : s;
  }

  static String shareUrl(String kode) => '$normalizedBase/l/$kode';

  static String? photoUrl(String? filename) {
    if (filename == null || filename.trim().isEmpty) return null;
    if (filename.startsWith('http://') || filename.startsWith('https://')) {
      return filename;
    }
    return '$normalizedBase/uploads/$filename';
  }
}
