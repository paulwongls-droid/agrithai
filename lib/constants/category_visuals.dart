import 'package:flutter/material.dart';

/// Icon + accent + optional bundled SVG for each main marketplace category (Thai keys).
///
/// SVGs live under [assets/images/categories/] (vector art from phosphor-icons/core).
/// [CategoryVisual.icon] is a Material Icons fallback when no SVG is shown.
class CategoryVisual {
  const CategoryVisual({
    required this.icon,
    required this.accent,
    this.svgAsset,
  });

  /// Material Icons fallback when no SVG or for default / unknown categories.
  final IconData icon;

  /// Chip border / tint colour (earthy palette).
  final Color accent;

  /// Asset path for optional vector override (same silhouette family as [icon]).
  final String? svgAsset;
}

// Natural, differentiated accents (clay, water, foliage, iron, grain, moss).
const CategoryVisual _categoryLivestock = CategoryVisual(
  icon: Icons.pets,
  accent: Color(0xFF8D4B3F),
  svgAsset: 'assets/images/categories/livestock.svg',
);

const CategoryVisual _categoryFish = CategoryVisual(
  icon: Icons.set_meal,
  accent: Color(0xFF1F6B8A),
  svgAsset: 'assets/images/categories/fish.svg',
);

const CategoryVisual _categoryCrops = CategoryVisual(
  icon: Icons.eco,
  accent: Color(0xFF4F8F3A),
  svgAsset: 'assets/images/categories/crops.svg',
);

const CategoryVisual _categoryMachinery = CategoryVisual(
  icon: Icons.agriculture,
  accent: Color(0xFF6E5648),
  svgAsset: 'assets/images/categories/machinery.svg',
);

const CategoryVisual _categoryInputs = CategoryVisual(
  icon: Icons.inventory_2,
  accent: Color(0xFFA67C2E),
  svgAsset: 'assets/images/categories/inputs.svg',
);

const CategoryVisual _categoryLand = CategoryVisual(
  icon: Icons.landscape,
  accent: Color(0xFF356A52),
  svgAsset: 'assets/images/categories/land.svg',
);

const Map<String, CategoryVisual> _mainCategoryVisuals =
    <String, CategoryVisual>{
      // Current taxonomy
      'สัตว์เลี้ยงและปศุสัตว์': _categoryLivestock,
      'ปลาและสัตว์น้ำ': _categoryFish,
      'พืชผักและผลไม้': _categoryCrops,
      'เครื่องจักรกลการเกษตร': _categoryMachinery,
      'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์': _categoryInputs,
      'ที่ดินและบริการ': _categoryLand,
      // Legacy mains (listings created before taxonomy update)
      'ปศุสัตว์': _categoryLivestock,
      'พืชผล': _categoryCrops,
      'ปัจจัยการผลิต': _categoryInputs,
      'เครื่องจักร': _categoryMachinery,
    };

const CategoryVisual _categoryDefault = CategoryVisual(
  icon: Icons.category,
  accent: Color(0xFF5F6368),
  svgAsset: null,
);

CategoryVisual categoryVisual(String categoryKey) {
  return _mainCategoryVisuals[categoryKey] ?? _categoryDefault;
}

/// Back-compat shims for existing call sites.
IconData listingCategoryIcon(String categoryKey) =>
    categoryVisual(categoryKey).icon;

Color listingCategoryAccent(String categoryKey) =>
    categoryVisual(categoryKey).accent;
