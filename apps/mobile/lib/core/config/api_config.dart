/// API and web base URLs. The API defaults to the live host (Render, free
/// plan); the web base points at the live Cloudflare Pages site until
/// `app.benthyo.com` exists. Override either with `--dart-define=...`.
class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    // Moves to https://api.benthyo.com/api/v1 when that domain is registered.
    defaultValue: 'https://benthyo-api.onrender.com/api/v1',
  );

  /// Dashboard / embed pages.
  ///
  /// Points at the live Cloudflare Pages deployment until `benthyo.com` is
  /// registered and `app.benthyo.com` is attached. Override with
  /// `--dart-define=WEB_BASE_URL=https://app.benthyo.com` once it is live.
  static const String webBaseUrl = String.fromEnvironment(
    'WEB_BASE_URL',
    defaultValue: 'https://benthyo-dashboard.pages.dev',
  );

  /// Host carried by share links (`/u/:username`, `/dive-logs/:id`,
  /// `/feed/post/:id`, `/trips/:id`). It is this app, not the dashboard: those
  /// are Flutter routes and the dashboard is a `BrowserRouter` serving only
  /// `/embed/...`. Points at the live deployment until `benthyo.com` exists.
  static const String publicWebUrl = String.fromEnvironment(
    'PUBLIC_WEB_URL',
    defaultValue: 'https://benthyo-app.pages.dev',
  );

  /// A share link to an app route. The Flutter web build uses hash routing
  /// (no URL strategy is set and `web/` ships no `_redirects`), so the route
  /// rides behind `/#`.
  static String shareLink(String path) {
    final route = path.startsWith('/') ? path : '/$path';
    return '$publicWebUrl/#$route';
  }

  /// The marketing site. Its `/relief` page draws the 3D seafloor around one
  /// record; the app links out to it because MapLibre terrain needs a browser
  /// canvas the Flutter app does not embed.
  static const String landingUrl = String.fromEnvironment(
    'LANDING_URL',
    defaultValue: 'https://benthyo.pages.dev',
  );

  /// Hosted legal pages, served by the landing site. The live URLs are
  /// https://benthyo.pages.dev/privacy and https://benthyo.pages.dev/terms;
  /// both are also linked from the sign-up notice and from Settings.
  static const String privacyPolicyUrl = '$landingUrl/privacy';
  static const String termsUrl = '$landingUrl/terms';
}
