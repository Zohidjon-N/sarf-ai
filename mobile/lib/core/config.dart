/// Build-time configuration, set with --dart-define=NAME=value.
abstract final class AppConfig {
  /// Override for local work: --dart-define=API_URL=http://127.0.0.1:8000
  static const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://nojdihoz-sarf-ai.hf.space');

  /// Must match the server's APP_TOKEN. Passed in at build time so it is never committed.
  static const appToken = String.fromEnvironment('APP_TOKEN');

  /// docs/privacy-policy.html, served by GitHub Pages.
  static const privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://zohidjon-n.github.io/sarf-ai/privacy-policy.html',
  );

  /// OAuth *Web application* client ID (same value as the backend's GOOGLE_CLIENT_ID).
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
}
