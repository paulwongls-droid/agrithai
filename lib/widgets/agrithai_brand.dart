import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Full-color logo on splash and login (farmer, buffalo, wordmark).
const String kAgrithaiSplashLogoAsset = 'assets/images/at_logo_54.png';

/// Preferred width for [AgrithaiSplashLogo] from available horizontal space.
double agrithaiSplashLogoWidth(double availableWidth) {
  return (availableWidth * 0.88).clamp(260.0, 420.0);
}

/// Splash / login hero logo — keep both screens on [kAgrithaiSplashLogoAsset].
class AgrithaiSplashLogo extends StatelessWidget {
  const AgrithaiSplashLogo({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      kAgrithaiSplashLogoAsset,
      width: width,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => Icon(
        Icons.eco_rounded,
        size: width * 0.45,
        color: AppColors.primaryGreen,
      ),
    );
  }
}

/// Farmer + buffalo silhouette (transparent PNG), tinted with [color] for app bars / splash.
class AgrithaiBuffaloMark extends StatelessWidget {
  const AgrithaiBuffaloMark({
    super.key,
    this.size = 20,
    required this.color,
  });

  /// Nominal height of the mark; width follows asset aspect ratio.
  final double size;
  final Color color;

  /// Processed asset (1024×485); keep in sync with `tool/strip_silhouette_white.dart` output.
  static const String _asset = 'assets/images/agrithai_buffalo_silhouette.png';
  static const double _aspect = 1024 / 485;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * _aspect,
      height: size,
      child: Image.asset(
        _asset,
        height: size,
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        color: color,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) =>
            Icon(Icons.pets_rounded, size: size, color: color),
      ),
    );
  }
}

/// [AppBar] title with buffalo mark + screen title (inherits app bar foreground color).
class BrandedAppBarTitle extends StatelessWidget {
  const BrandedAppBarTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final Color fg =
        Theme.of(context).appBarTheme.foregroundColor ?? AppColors.white;
    return Row(
      children: <Widget>[
        AgrithaiBuffaloMark(size: 18, color: fg),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.appBarTitle.copyWith(color: fg),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
