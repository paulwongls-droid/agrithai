import 'package:flutter/material.dart';

class AppText {
  const AppText._();

  static bool isThai(BuildContext context) {
    return Localizations.localeOf(context).languageCode == 'th';
  }

  static String t(BuildContext context, String thai, String english) {
    return isThai(context) ? thai : english;
  }
}
