import 'package:flutter/widgets.dart';

import '../app_navigator.dart';

/// Listing id to open after cold start (e.g. from `getInitialLink`) or after login.
class PendingDeepLink {
  PendingDeepLink._();

  static String? _listingId;

  static void setListingId(String id) {
    if (id.isEmpty) return;
    _listingId = id;
  }

  static String? takeListingId() {
    final String? v = _listingId;
    _listingId = null;
    return v;
  }

  /// Call after navigating to home so a stored id opens [ListingDetailScreen].
  static void openListingIfPendingAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final String? id = takeListingId();
      if (id == null) return;
      appNavigatorKey.currentState?.pushNamed('/listing-detail', arguments: id);
    });
  }
}
