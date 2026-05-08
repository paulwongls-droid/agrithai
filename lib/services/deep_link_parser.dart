import '../constants/listing_share_config.dart';

class DeepLinkParser {
  DeepLinkParser._();

  /// Resolves listing id from `agrithai://open-listing?id=` or optional HTTPS paths `/l/{id}`.
  static String? listingIdFromUri(Uri? uri) {
    if (uri == null) return null;
    if (uri.scheme == ListingShareConfig.scheme &&
        uri.host == ListingShareConfig.deepLinkHost) {
      final String? id = uri.queryParameters['id'];
      if (id != null && id.isNotEmpty) return id;
    }
    if (uri.scheme == 'https' || uri.scheme == 'http') {
      final List<String> segs = uri.pathSegments;
      if (segs.length >= 2 && segs[0] == 'l') {
        final String id = segs[1];
        if (id.isNotEmpty) return Uri.decodeComponent(id);
      }
    }
    return null;
  }
}
