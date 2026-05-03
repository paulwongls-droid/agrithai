import 'dart:convert';

import 'package:flutter/services.dart';

/// Loads `assets/data/thai_amphoe.json` once at startup.
///
/// Keys are province names (Thai, canonical — same as [thaiProvinces]).
/// Each value is a list of districts stored as Thai strings for persistence;
/// English labels are resolved per-province via [amphoeEnglishFor].
class ThaiAmphoeRepository {
  ThaiAmphoeRepository._();

  static const String assetPath = 'assets/data/thai_amphoe.json';

  static Map<String, List<String>>? _thaiByProvince;
  static Map<String, Map<String, String>>? _englishByProvince;

  /// Province → list of amphoe names (Thai) for dropdowns and Firestore.
  static Map<String, List<String>> get map {
    final Map<String, List<String>>? m = _thaiByProvince;
    if (m == null) {
      throw StateError(
        'ThaiAmphoeRepository.ensureLoaded() must be awaited before runApp.',
      );
    }
    return m;
  }

  /// English district label when [province] and stored Thai [amphoeTh] are known.
  static String? amphoeEnglishFor(String province, String amphoeTh) {
    final Map<String, Map<String, String>>? nested = _englishByProvince;
    if (nested == null) return null;
    if (province.isEmpty || amphoeTh.isEmpty) return null;
    return nested[province]?[amphoeTh];
  }

  static Future<void> ensureLoaded() async {
    if (_thaiByProvince != null) return;
    final String raw = await rootBundle.loadString(assetPath);
    final Object? decoded = json.decode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('thai_amphoe.json: expected JSON object');
    }

    final Map<String, List<String>> thai = <String, List<String>>{};
    final Map<String, Map<String, String>> english =
        <String, Map<String, String>>{};

    decoded.forEach((String province, dynamic v) {
      if (v is! List<dynamic>) {
        throw FormatException('thai_amphoe.json: bad list for $province');
      }
      final List<String> thaiNames = <String>[];
      final Map<String, String> enRow = <String, String>{};

      for (final dynamic item in v) {
        if (item is String) {
          thaiNames.add(item);
          continue;
        }
        if (item is Map<String, dynamic>) {
          final String? th = item['th'] as String?;
          final String? en = item['en'] as String?;
          if (th == null || th.isEmpty) continue;
          thaiNames.add(th);
          if (en != null && en.isNotEmpty) {
            enRow[th] = en;
          }
          continue;
        }
        throw FormatException(
          'thai_amphoe.json: expected object or string in $province',
        );
      }
      thai[province] = thaiNames;
      if (enRow.isNotEmpty) {
        english[province] = enRow;
      }
    });

    _thaiByProvince = thai;
    _englishByProvince = english;
  }
}
