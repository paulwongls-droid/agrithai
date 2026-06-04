import 'package:flutter/material.dart';

import '../app_locale.dart';

class AppText {
  const AppText._();

  /// Uses [AppLocale] when present (same source as the in-app language switcher),
  /// otherwise [Localizations] (e.g. tests or pre-bootstrap screens).
  static bool isThai(BuildContext context) {
    final AppLocale? appLocale = context
        .dependOnInheritedWidgetOfExactType<AppLocale>();
    if (appLocale != null) {
      return appLocale.locale.languageCode == 'th';
    }
    return Localizations.localeOf(context).languageCode == 'th';
  }

  static String t(BuildContext context, String thai, String english) {
    return isThai(context) ? thai : english;
  }
}
