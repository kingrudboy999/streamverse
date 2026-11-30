/// App configuration.
///
/// CUSTOM_CATALOG_URL points to a JSON feed of your own full-movie .mp4 files.
/// Set it at build time with:
///   flutter build web --dart-define=CUSTOM_CATALOG_URL=https://.../catalog.json
/// or just edit the default below (e.g. a GitHub raw URL or Cloudflare R2 link).
///
/// catalog.json format (array of):
///   { "id", "title", "category", "year", "posterUrl", "mp4Url", "description" }
const String kCustomCatalogUrl =
    String.fromEnvironment('CUSTOM_CATALOG_URL', defaultValue: '');

/// Production origin that hosts our serverless API proxies (api/*.js).
///
/// The AnimeDoc API key lives only inside the `/api/animedoc` serverless
/// function (never in client code), so on native Android — where there is no
/// same-origin — we must call the deployed proxy at this origin. On web we use
/// the same origin we're served from.
const String kApiOrigin = String.fromEnvironment(
  'API_ORIGIN',
  defaultValue: 'https://streamverse-pied-phi.vercel.app',
);
