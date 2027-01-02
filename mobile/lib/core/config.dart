/// Build-time configuration, set with --dart-define=NAME=value.
abstract final class AppConfig {
  /// Replace with your real policy before publishing.
  static const privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://example.com/privacy',
  );

  /// OAuth *Web application* client ID (same value as the backend's GOOGLE_CLIENT_ID).
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
}
