class AppConfig {
  AppConfig._();

  /// Default `http://127.0.0.1:3000` supaya langsung jalan dengan `flutter run` di:
  /// - Browser (Chrome / Edge) & Windows
  /// - HP Android via kabel USB (setelah sekali `adb reverse tcp:3000 tcp:3000`)
  ///
  /// Untuk Emulator Android: `--dart-define=API_BASE_URL=http://10.0.2.2:3000`
  /// Untuk HP via Wi-Fi LAN: `--dart-define=API_BASE_URL=http://192.168.x.x:3000`
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:3000',
  );

  static String get normalizedBase =>
      apiBaseUrl.endsWith('/') ? apiBaseUrl.substring(0, apiBaseUrl.length - 1) : apiBaseUrl;

  static String shareUrl(String kode) => '$normalizedBase/l/$kode';

  static String? photoUrl(String? filename) {
    if (filename == null || filename.trim().isEmpty) return null;
    if (filename.startsWith('http://') || filename.startsWith('https://')) {
      return filename;
    }
    return '$normalizedBase/uploads/$filename';
  }
}
