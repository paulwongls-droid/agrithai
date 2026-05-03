import 'package:flutter/material.dart';

class AppColors {
  static const Color primaryGreen = Color(0xFF2E7D32);
  static const Color white = Colors.white;
  static const Color black87 = Colors.black87;
  static const Color black54 = Colors.black54;
  static const Color danger = Colors.red;

  static Color primaryTint06 = primaryGreen.withValues(alpha: 0.06);
  static Color primaryTint08 = primaryGreen.withValues(alpha: 0.08);
  static Color primaryTint12 = primaryGreen.withValues(alpha: 0.12);
  static Color primaryTint15 = primaryGreen.withValues(alpha: 0.15);

  const AppColors._();
}

class AppTextStyles {
  static const TextStyle sectionTitle = TextStyle(fontWeight: FontWeight.w700);
  static const TextStyle sectionBody = TextStyle(fontWeight: FontWeight.w600);

  /// App bar / screen title (bold).
  static const TextStyle appBarTitle = sectionTitle;

  /// Heading inside a card (e.g. login profile step).
  static const TextStyle cardFormTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );

  /// Single-line title on compact listing cards (e.g. home grid).
  static const TextStyle listingCardTitle = TextStyle(
    fontWeight: FontWeight.w600,
  );

  /// Price line with brand accent.
  static const TextStyle priceEmphasis = TextStyle(
    color: AppColors.primaryGreen,
    fontWeight: FontWeight.w700,
  );

  /// Dense row title (e.g. my listings row).
  static const TextStyle cardTitle = TextStyle(
    fontWeight: FontWeight.w700,
    fontSize: 15,
  );

  /// Secondary meta on listing cards (location, seller).
  static const TextStyle listingMeta = TextStyle(
    color: Color(0xFF616161),
    fontSize: 12,
  );

  /// Tertiary caption (posted date, small hints).
  static const TextStyle listingCaption = TextStyle(
    color: Color(0xFF757575),
    fontSize: 11,
  );

  /// Choice chip label when selected (combine with [copyWith] for color).
  static const TextStyle choiceChipSelected = TextStyle(
    fontWeight: FontWeight.w600,
  );

  /// Choice chip label when unselected.
  static const TextStyle choiceChipUnselected = TextStyle(
    fontWeight: FontWeight.w400,
  );

  /// Small pill / status label (combine with [copyWith] for color).
  static const TextStyle badgeLabel = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle profileLabel = TextStyle(
    fontSize: 13,
    color: AppColors.black54,
  );
  static const TextStyle profileValue = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  /// Name in profile header.
  static const TextStyle profileDisplayName = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );

  /// Status line under profile name (use [copyWith] for color).
  static const TextStyle profileStatusLine = TextStyle(
    fontWeight: FontWeight.w600,
  );

  const AppTextStyles._();
}
