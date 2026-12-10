class AppConstants {
  AppConstants._();

  static const String appName = 'GazTakip';
  static const String appTagline = 'QR Kodlu Gaz Tüpü & Depo El Terminali';

  /// Live Cloudflare Workers + D1 + Durable Objects backend URL.
  /// Can be overridden at build time with:
  /// flutter build apk --release --dart-define=CLOUDFLARE_API_URL=https://...
  /// or changed at runtime from the in-app Cloudflare settings screen.
  static const String defaultCloudflareApiUrl = String.fromEnvironment(
    'CLOUDFLARE_API_URL',
    defaultValue: 'https://gaz-takip-api.ogulcankaratas185.workers.dev',
  );

  // Hive Box Names
  static const String boxSettings = 'settings_box';
  static const String boxUsers = 'users_box';
  static const String boxGasTypes = 'gas_types_box';
  static const String boxCustomers = 'customers_box';
  static const String boxCylinders = 'cylinders_box';
  static const String boxTransactions = 'transactions_box';
  static const String boxSyncQueue = 'sync_queue_box';

  // Settings keys
  static const String keyCurrentUserId = 'current_user_id';
  static const String keyCloudflareUrl = 'cloudflare_api_url';
  static const String keyCloudflareAuthToken = 'cloudflare_auth_token';
  static const String keyCloudSyncEnabled = 'cloud_sync_enabled';
  static const String keyDarkMode = 'dark_mode';
  static const String keySeeded = 'demo_seeded_v1';
  static const String keyLastSyncAt = 'last_sync_at';

  // Scanner Debounce
  static const Duration serialScanDebounce = Duration(seconds: 2);

  // Default Volume Options (Liters)
  static const List<int> defaultVolumes = [10, 12, 20, 24, 40, 45, 50];
}
