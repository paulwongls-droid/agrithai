/// Share & deep-link configuration for listings.
///
/// **Custom scheme** `agrithai://open-listing?id=…` opens the app (Android + iOS).
///
/// **HTTPS** defaults to Firebase Hosting (`public/listing.html`, rewrites `/l/**`).
/// Deploy: `firebase deploy --only hosting`. Override base with
/// `--dart-define=LISTING_HTTPS_SHARE_BASE=https://your.domain/l`.
///
/// For Android **verified** App Links, copy [tool/assetlinks.json.example] to
/// `public/.well-known/assetlinks.json`, fill SHA-256, deploy hosting, then add
/// `android:autoVerify="true"` on the HTTPS intent-filter in AndroidManifest.xml.
class ListingShareConfig {
  ListingShareConfig._();

  static const String androidPackageId = 'com.agri.thai.agrithai';

  /// Deep link host (must match Android intent-filter + iOS URL handler).
  static const String deepLinkHost = 'open-listing';

  /// Custom URL scheme (must match platform config).
  static const String scheme = 'agrithai';

  static String listingDeepLink(String listingId) {
    final String q = Uri.encodeQueryComponent(listingId);
    return '$scheme://$deepLinkHost?id=$q';
  }

  /// Default: Firebase Hosting site for this project (`firebase deploy --only hosting`).
  /// Override: `--dart-define=LISTING_HTTPS_SHARE_BASE=https://your.domain/l`
  static const String httpsShareBase = String.fromEnvironment(
    'LISTING_HTTPS_SHARE_BASE',
    defaultValue: 'https://agrithai-4a10a.web.app/l',
  );

  /// Public web URL when [httpsShareBase] is set (helps users without the app).
  static String? listingHttpsUrl(String listingId) {
    final String base = httpsShareBase.trim();
    if (base.isEmpty) return null;
    final String norm = base.endsWith('/') ? base : '$base/';
    return '$norm${Uri.encodeComponent(listingId)}';
  }

  static String playStoreUrl() =>
      'https://play.google.com/store/apps/details?id=$androidPackageId';

  /// Set when the app is on the App Store, e.g. `--dart-define=IOS_APP_STORE_URL=https://apps.apple.com/app/id123`
  static const String iosAppStoreUrl = String.fromEnvironment(
    'IOS_APP_STORE_URL',
    defaultValue: '',
  );
}
