class AppConfig {
  AppConfig._();

  static const String appName = 'Konterku';

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://konterku-api.unaux.com',
  );
}
