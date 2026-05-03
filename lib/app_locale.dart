import 'package:flutter/material.dart';

class AppLocale extends InheritedWidget {
  const AppLocale({
    super.key,
    required this.locale,
    required this.setLocale,
    required super.child,
  });

  final Locale locale;
  final ValueChanged<Locale> setLocale;

  static AppLocale of(BuildContext context) {
    final AppLocale? result = context
        .dependOnInheritedWidgetOfExactType<AppLocale>();
    assert(result != null, 'No AppLocale found in context');
    return result!;
  }

  @override
  bool updateShouldNotify(AppLocale oldWidget) => locale != oldWidget.locale;
}
