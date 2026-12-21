/// Konfigurasi kredensial Supabase untuk proyek "ninabumi".
///
/// Cara mengisi:
/// 1. Buka Dashboard Supabase -> Project "ninabumi" -> Settings -> API (atau tombol Connect).
/// 2. Salin Project URL dan Publishable Key (anon key) ke bawah ini, ATAU
///    lewatkan saat build via `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.
class SupabaseConfig {
  static const String _defaultUrl = 'https://etokmffqqesxelwlpbdi.supabase.co';
  static const String _defaultAnonKey =
      'sb_publishable_plqLad89cqAJWMDZwjvn8Q_VuZOhb9W';

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static String get url => _envUrl.trim().isNotEmpty ? _envUrl.trim() : _defaultUrl;

  static String get anonKey =>
      _envKey.trim().isNotEmpty ? _envKey.trim() : _defaultAnonKey;

  static const String redirectUrl = 'ninabumi://login-callback';

  /// True jika URL & Key sudah diisi dengan kredensial proyek Supabase asli.
  static bool get isConfigured =>
      url.startsWith('https://') &&
      !url.contains('YOUR-PROJECT-ID') &&
      anonKey.isNotEmpty &&
      !anonKey.contains('YOUR-SUPABASE');
}
