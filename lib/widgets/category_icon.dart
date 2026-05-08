import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../constants/category_visuals.dart';

/// Category glyph: prefers bundled SVG when configured, otherwise Phosphor icon font.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon({
    super.key,
    required this.categoryKey,
    this.size = 26,
    this.color,
  });

  final String categoryKey;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final CategoryVisual v = categoryVisual(categoryKey);
    final Color tint = color ?? v.accent;
    final String? asset = v.svgAsset;
    if (asset != null && asset.isNotEmpty) {
      return SvgPicture.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      );
    }
    return Icon(v.icon, size: size, color: tint);
  }
}
