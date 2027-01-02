/// Build-time configuration, set with --dart-define=NAME=value.
abstract final class AppConfig {
  /// docs/privacy-policy.html, served by GitHub Pages.
  static const privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://zohidjon-n.github.io/sarf-ai/privacy-policy.html',
  );

  /// OAuth *Web application* client ID (same value as the backend's GOOGLE_CLIENT_ID).
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
}
