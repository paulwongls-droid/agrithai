import 'package:flutter/widgets.dart';

import '../constants/listing_categories.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';

/// Single-line price for cards, subtitles, and share text.
String listingPriceDisplaySubtitle(BuildContext context, ListingModel listing) {
  if (isNegotiablePriceUnit(listing.priceUnit) && listing.price <= 0) {
    return AppText.t(context, 'ต่อรองได้', 'Negotiable');
  }
  return '฿${listing.price.toStringAsFixed(0)} · ${priceUnitLabel(context, listing.priceUnit)}';
}
