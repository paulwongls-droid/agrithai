import 'package:flutter/widgets.dart';

import '../l10n/app_text.dart';
import '../models/listing_model.dart';

/// Resolved title/description for the viewer's UI language.
class ListingLocalizedResolution {
  const ListingLocalizedResolution({
    required this.text,
    required this.isMachineTranslated,
  });

  final String text;
  final bool isMachineTranslated;
}

bool _isThaiScriptRune(int codePoint) {
  return codePoint >= 0x0E00 && codePoint <= 0x0E7F;
}

bool _isLatinLetterRune(int codePoint) {
  return (codePoint >= 0x41 && codePoint <= 0x5a) ||
      (codePoint >= 0x61 && codePoint <= 0x7a);
}

/// Heuristic when [ListingModel.contentLocale] is missing (legacy listings).
String inferListingContentLocaleFromCopy(String title, String description) {
  final String sample =
      title.trim().isNotEmpty ? title.trim() : description.trim();
  if (sample.isEmpty) {
    return 'th';
  }
  int thai = 0;
  int latin = 0;
  for (final int r in sample.runes) {
    if (_isThaiScriptRune(r)) {
      thai++;
    } else if (_isLatinLetterRune(r)) {
      latin++;
    }
  }
  if (thai == 0 && latin > 0) {
    return 'en';
  }
  if (latin > thai * 2 && latin >= 3) {
    return 'en';
  }
  return 'th';
}

/// Uses stored detection when present; otherwise infers from title + description
/// (description helps disambiguate short titles) and [ListingModel.contentLocale]
/// when the title is empty.
String listingEffectiveTitleLocale(ListingModel listing) {
  final String raw = listing.titleSourceLocale.trim().toLowerCase();
  if (raw == 'th' || raw == 'en') {
    return raw;
  }
  final String primaryTitle = listing.title.trim();
  if (primaryTitle.isNotEmpty) {
    return inferListingContentLocaleFromCopy(
      listing.title,
      listing.description,
    );
  }
  final String content = listing.contentLocale.trim().toLowerCase();
  if (content == 'th' || content == 'en') {
    return content;
  }
  return inferListingContentLocaleFromCopy(
    listing.title,
    listing.description,
  );
}

/// Uses stored detection when present; otherwise infers from title + description
/// ([ListingModel.title] helps when the description is empty) and [contentLocale]
/// when the description is empty.
String listingEffectiveDescriptionLocale(ListingModel listing) {
  final String raw = listing.descriptionSourceLocale.trim().toLowerCase();
  if (raw == 'th' || raw == 'en') {
    return raw;
  }
  final String primaryDesc = listing.description.trim();
  if (primaryDesc.isNotEmpty) {
    return inferListingContentLocaleFromCopy(
      listing.title,
      listing.description,
    );
  }
  final String content = listing.contentLocale.trim().toLowerCase();
  if (content == 'th' || content == 'en') {
    return content;
  }
  return inferListingContentLocaleFromCopy(
    listing.title,
    listing.description,
  );
}

ListingLocalizedResolution resolveListingTitleForDisplay(
  ListingModel listing,
  BuildContext context,
) {
  final bool wantThai = AppText.isThai(context);
  final String source = listingEffectiveTitleLocale(listing);
  final bool viewerMatchesSource =
      (wantThai && source == 'th') || (!wantThai && source == 'en');
  final String primary = listing.title.trim();
  if (viewerMatchesSource) {
    return ListingLocalizedResolution(
      text: primary,
      isMachineTranslated: false,
    );
  }
  final String translated = listing.titleTranslated.trim();
  if (translated.isNotEmpty) {
    return ListingLocalizedResolution(
      text: translated,
      isMachineTranslated: true,
    );
  }
  return ListingLocalizedResolution(
    text: primary,
    isMachineTranslated: false,
  );
}

ListingLocalizedResolution resolveListingDescriptionForDisplay(
  ListingModel listing,
  BuildContext context,
) {
  final bool wantThai = AppText.isThai(context);
  final String source = listingEffectiveDescriptionLocale(listing);
  final bool viewerMatchesSource =
      (wantThai && source == 'th') || (!wantThai && source == 'en');
  final String primary = listing.description.trim();
  if (viewerMatchesSource) {
    return ListingLocalizedResolution(
      text: primary,
      isMachineTranslated: false,
    );
  }
  final String translated = listing.descriptionTranslated.trim();
  if (translated.isNotEmpty) {
    return ListingLocalizedResolution(
      text: translated,
      isMachineTranslated: true,
    );
  }
  return ListingLocalizedResolution(
    text: primary,
    isMachineTranslated: false,
  );
}

String translatedListingHintLabel(BuildContext context) {
  return AppText.t(context, '(แปลแล้ว)', '(Translated)');
}
