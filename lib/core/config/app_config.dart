/// Runtime app configuration. The public catalog API needs no app ID or user token.
abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'SATRIAPLAY_API_BASE_URL',
    defaultValue: 'https://anime.haidarxd.my.id/api',
  );
}
