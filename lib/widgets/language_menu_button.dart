import 'package:flutter/material.dart';

import '../app_locale.dart';
import '../constants/app_colors.dart';
import '../l10n/app_text.dart';

class LanguageMenuButton extends StatelessWidget {
  const LanguageMenuButton({super.key, this.iconColor});

  final Color? iconColor;

  String _labelFor(Locale locale) {
    return locale.languageCode == 'th' ? 'ไทย' : 'English';
  }

  @override
  Widget build(BuildContext context) {
    final appLocale = AppLocale.of(context);
    final currentLocale = appLocale.locale;
    final Color resolvedColor = iconColor ?? AppColors.primaryGreen;

    return PopupMenuButton<Locale>(
      tooltip: AppText.t(context, 'เลือกภาษา', 'Select language'),
      onSelected: appLocale.setLocale,
      itemBuilder: (context) => const <PopupMenuEntry<Locale>>[
        PopupMenuItem<Locale>(value: Locale('th'), child: Text('ไทย')),
        PopupMenuItem<Locale>(value: Locale('en'), child: Text('English')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primaryTint06,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: resolvedColor.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.language, size: 18, color: resolvedColor),
            const SizedBox(width: 6),
            Text(
              _labelFor(currentLocale),
              style: TextStyle(
                color: resolvedColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
