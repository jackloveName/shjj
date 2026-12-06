abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'SHJJ_API_BASE_URL',
    defaultValue: 'https://shjj.makcabxa02y.icu',
  );

  static Uri apiUri(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$apiBaseUrl$normalizedPath');
  }
}
