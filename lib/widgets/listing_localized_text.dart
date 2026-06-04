import 'package:flutter/material.dart';

import '../models/listing_model.dart';
import '../services/listing_translation_service.dart';
import '../utils/listing_localized_copy.dart';

/// Title line with a de-emphasized grey "(Translated)" suffix when applicable.
class ListingLocalizedTitleText extends StatelessWidget {
  const ListingLocalizedTitleText({
    super.key,
    required this.listing,
    this.style,
    this.maxLines = 1,
    this.textAlign,
  });

  final ListingModel listing;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    ListingTranslationService.scheduleBackfillIfTranslationsMissing(listing);
    final ListingLocalizedResolution r =
        resolveListingTitleForDisplay(listing, context);
    final TextStyle? base = style;
    if (!r.isMachineTranslated) {
      return Text(
        r.text,
        style: base,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
      );
    }
    final double hintSize =
        ((base?.fontSize ?? Theme.of(context).textTheme.bodyMedium?.fontSize) ??
                14) *
            0.82;
    final TextStyle hintStyle = TextStyle(
      fontFamily: base?.fontFamily,
      fontFamilyFallback: base?.fontFamilyFallback,
      fontSize: hintSize,
      color: Colors.grey.shade600.withValues(alpha: 0.72),
      fontWeight: FontWeight.w400,
      letterSpacing: 0.15,
      height: 1.2,
    );
    return Text.rich(
      TextSpan(
        style: base,
        children: <InlineSpan>[
          TextSpan(text: r.text),
          TextSpan(
            text: ' ${translatedListingHintLabel(context)}',
            style: hintStyle,
          ),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
    );
  }
}

/// Description body with a muted "(Translated)" line when showing translation.
class ListingLocalizedDescriptionBlock extends StatelessWidget {
  const ListingLocalizedDescriptionBlock({
    super.key,
    required this.listing,
    required this.emptyPlaceholder,
    this.style,
  });

  final ListingModel listing;
  final String emptyPlaceholder;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    ListingTranslationService.scheduleBackfillIfTranslationsMissing(listing);
    final ListingLocalizedResolution r =
        resolveListingDescriptionForDisplay(listing, context);
    if (r.text.isEmpty) {
      return Text(emptyPlaceholder, style: style);
    }
    final TextStyle base =
        style ?? const TextStyle(height: 1.45);
    final TextStyle hintStyle = TextStyle(
      fontSize: (base.fontSize ?? 14) * 0.86,
      color: Colors.grey.shade600.withValues(alpha: 0.72),
      fontWeight: FontWeight.w400,
      letterSpacing: 0.15,
      height: 1.25,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(r.text, style: base),
        if (r.isMachineTranslated) ...<Widget>[
          const SizedBox(height: 8),
          Text(translatedListingHintLabel(context), style: hintStyle),
        ],
      ],
    );
  }
}
