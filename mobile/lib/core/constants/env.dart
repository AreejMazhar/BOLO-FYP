import 'package:flutter/foundation.dart';

/// Build-time configuration via --dart-define. Example:
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000 --dart-define=BOLO_ENV=development
/// flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com --dart-define=BOLO_ENV=production
class Env {
  Env._();

  static const String environment = String.fromEnvironment('BOLO_ENV', defaultValue: 'development');
  static const String _apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  /// Optional demo parent account for testing. Only offered in non-release, non-production builds.
  /// It is a normal Firebase account: it does not bypass authentication or security rules.
  static const String demoAccountEmail = String.fromEnvironment('DEMO_ACCOUNT_EMAIL', defaultValue: '');
  static const String demoAccountPassword = String.fromEnvironment('DEMO_ACCOUNT_PASSWORD', defaultValue: '');

  static bool get isProduction => environment == 'production';

  static bool get demoAccountEnabled =>
      !kReleaseMode && !isProduction && demoAccountEmail.isNotEmpty && demoAccountPassword.isNotEmpty;

  /// Development default is the Android emulator's alias for the host machine.
  /// Release/production builds never fall back to a local address.
  static String? get apiBaseUrl {
    if (_apiBaseUrl.isNotEmpty) {
      if ((kReleaseMode || isProduction) && _isLocal(_apiBaseUrl)) return null;
      return _apiBaseUrl;
    }
    if (kReleaseMode || isProduction) return null;
    return 'http://10.0.2.2:8000';
  }

  static bool _isLocal(String url) =>
      url.contains('localhost') || url.contains('127.0.0.1') || url.contains('10.0.2.2');

  static const shareText =
      'Bolo – playful Urdu speaking practice for children aged 5–8. A home-practice companion, not a diagnostic tool.';
  static const shareLink = String.fromEnvironment('SHARE_LINK', defaultValue: 'https://github.com/');
}
