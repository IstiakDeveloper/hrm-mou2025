enum AppFlavor { development, staging, production }

/// Chosen at build time with --dart-define.
class AppEnvironment {
  const AppEnvironment({required this.flavor, required this.apiBaseUrl, required this.appVersion});

  final AppFlavor flavor;
  final String apiBaseUrl;
  final String appVersion;

  static const _productionUrl = 'https://hrm.mousumibd.org/api/v1';

  static AppEnvironment fromDartDefine() => resolve(
        flavorName: const String.fromEnvironment('FLAVOR', defaultValue: 'development'),
        apiUrl: const String.fromEnvironment('API_BASE_URL'),
        appVersion: const String.fromEnvironment('APP_VERSION', defaultValue: '2.0.2'),
      );

  static AppEnvironment resolve({required String flavorName, required String apiUrl, required String appVersion}) {
    final flavor = AppFlavor.values.asNameMap()[flavorName] ?? AppFlavor.development;
    final url = apiUrl.isNotEmpty
        ? apiUrl
        : switch (flavor) {
            AppFlavor.production => _productionUrl,
            // Never fall back to production: a test build must not touch real data.
            AppFlavor.staging => throw StateError('Staging builds need --dart-define=API_BASE_URL=...'),
            AppFlavor.development => 'http://10.0.2.2:8000/api/v1',
          };
    if (flavor != AppFlavor.development && !url.startsWith('https://')) {
      throw StateError('Only HTTPS is allowed outside development.');
    }
    return AppEnvironment(flavor: flavor, apiBaseUrl: url, appVersion: appVersion);
  }
}
