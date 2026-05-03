import 'package:flutter/widgets.dart';

import '../services/thai_amphoe_repository.dart';

// ---------------------------------------------------------------------------
// Location display (Thai canonical storage → locale-aware UI)
//
// - Firestore / queries / filters: always use Thai strings from
//   [thaiProvinces] / [thaiAmphoe] as the stored value. Amphoe lists are loaded
//   from `assets/data/thai_amphoe.json` at startup ([ThaiAmphoeRepository]).
// - UI: use [provinceLabel] / [amphoeLabel] with [BuildContext], or the
//   widgets in `lib/widgets/localized_location_widgets.dart`.
// - Push notifications, background handlers, or server payloads that only
//   carry Thai codes: use [provinceLabelForLocale], [amphoeLabelForLocale],
//   or [locationSummaryForLocale] with the same [Locale] you persist for the
//   app (e.g. from SharedPreferences), not [BuildContext].
// ---------------------------------------------------------------------------

bool isThaiLocale(Locale locale) => locale.languageCode == 'th';

const List<String> thaiProvinces = <String>[
  'กระบี่',
  'กรุงเทพมหานคร',
  'กาญจนบุรี',
  'กาฬสินธุ์',
  'กำแพงเพชร',
  'ขอนแก่น',
  'จันทบุรี',
  'ฉะเชิงเทรา',
  'ชลบุรี',
  'ชัยนาท',
  'ชัยภูมิ',
  'ชุมพร',
  'เชียงราย',
  'เชียงใหม่',
  'ตรัง',
  'ตราด',
  'ตาก',
  'นครนายก',
  'นครปฐม',
  'นครพนม',
  'นครราชสีมา',
  'นครศรีธรรมราช',
  'นครสวรรค์',
  'นนทบุรี',
  'นราธิวาส',
  'น่าน',
  'บึงกาฬ',
  'บุรีรัมย์',
  'ปทุมธานี',
  'ประจวบคีรีขันธ์',
  'ปราจีนบุรี',
  'ปัตตานี',
  'พระนครศรีอยุธยา',
  'พะเยา',
  'พังงา',
  'พัทลุง',
  'พิจิตร',
  'พิษณุโลก',
  'เพชรบุรี',
  'เพชรบูรณ์',
  'แพร่',
  'ภูเก็ต',
  'มหาสารคาม',
  'มุกดาหาร',
  'แม่ฮ่องสอน',
  'ยโสธร',
  'ยะลา',
  'ร้อยเอ็ด',
  'ระนอง',
  'ระยอง',
  'ราชบุรี',
  'ลพบุรี',
  'ลำปาง',
  'ลำพูน',
  'เลย',
  'ศรีสะเกษ',
  'สกลนคร',
  'สงขลา',
  'สตูล',
  'สมุทรปราการ',
  'สมุทรสงคราม',
  'สมุทรสาคร',
  'สระแก้ว',
  'สระบุรี',
  'สิงห์บุรี',
  'สุโขทัย',
  'สุพรรณบุรี',
  'สุราษฎร์ธานี',
  'สุรินทร์',
  'หนองคาย',
  'หนองบัวลำภู',
  'อ่างทอง',
  'อำนาจเจริญ',
  'อุดรธานี',
  'อุตรดิตถ์',
  'อุทัยธานี',
  'อุบลราชธานี',
];

const List<String> thaiRegions = <String>[
  'ภาคเหนือ',
  'ภาคตะวันออกเฉียงเหนือ',
  'ภาคกลาง',
  'ภาคตะวันออก',
  'ภาคตะวันตก',
  'ภาคใต้',
];

const Map<String, List<String>> thaiRegionProvinces = <String, List<String>>{
  'ภาคเหนือ': <String>[
    'เชียงใหม่',
    'เชียงราย',
    'น่าน',
    'พะเยา',
    'แพร่',
    'แม่ฮ่องสอน',
    'ลำปาง',
    'ลำพูน',
    'อุตรดิตถ์',
  ],
  'ภาคตะวันออกเฉียงเหนือ': <String>[
    'กาฬสินธุ์',
    'ขอนแก่น',
    'ชัยภูมิ',
    'นครพนม',
    'นครราชสีมา',
    'บึงกาฬ',
    'บุรีรัมย์',
    'มหาสารคาม',
    'มุกดาหาร',
    'ยโสธร',
    'ร้อยเอ็ด',
    'เลย',
    'ศรีสะเกษ',
    'สกลนคร',
    'สุรินทร์',
    'หนองคาย',
    'หนองบัวลำภู',
    'อุดรธานี',
    'อุบลราชธานี',
    'อำนาจเจริญ',
  ],
  'ภาคกลาง': <String>[
    'กรุงเทพมหานคร',
    'กำแพงเพชร',
    'ชัยนาท',
    'นครนายก',
    'นครปฐม',
    'นครสวรรค์',
    'นนทบุรี',
    'ปทุมธานี',
    'พระนครศรีอยุธยา',
    'พิจิตร',
    'พิษณุโลก',
    'เพชรบูรณ์',
    'ลพบุรี',
    'สมุทรปราการ',
    'สมุทรสงคราม',
    'สมุทรสาคร',
    'สระบุรี',
    'สิงห์บุรี',
    'สุโขทัย',
    'สุพรรณบุรี',
    'อ่างทอง',
    'อุทัยธานี',
  ],
  'ภาคตะวันออก': <String>[
    'จันทบุรี',
    'ฉะเชิงเทรา',
    'ชลบุรี',
    'ตราด',
    'ปราจีนบุรี',
    'ระยอง',
    'สระแก้ว',
  ],
  'ภาคตะวันตก': <String>[
    'กาญจนบุรี',
    'ตาก',
    'ประจวบคีรีขันธ์',
    'เพชรบุรี',
    'ราชบุรี',
  ],
  'ภาคใต้': <String>[
    'กระบี่',
    'ชุมพร',
    'ตรัง',
    'นครศรีธรรมราช',
    'นราธิวาส',
    'ปัตตานี',
    'พังงา',
    'พัทลุง',
    'ภูเก็ต',
    'ยะลา',
    'ระนอง',
    'สงขลา',
    'สตูล',
    'สุราษฎร์ธานี',
  ],
};

/// Province → amphoe (district) names in Thai; loaded from JSON at startup.
Map<String, List<String>> get thaiAmphoe => ThaiAmphoeRepository.map;

const Map<String, String> _provinceEn = <String, String>{
  'กระบี่': 'Krabi',
  'กรุงเทพมหานคร': 'Bangkok',
  'กาญจนบุรี': 'Kanchanaburi',
  'กาฬสินธุ์': 'Kalasin',
  'กำแพงเพชร': 'Kamphaeng Phet',
  'ขอนแก่น': 'Khon Kaen',
  'จันทบุรี': 'Chanthaburi',
  'ฉะเชิงเทรา': 'Chachoengsao',
  'ชลบุรี': 'Chonburi',
  'ชัยนาท': 'Chai Nat',
  'ชัยภูมิ': 'Chaiyaphum',
  'ชุมพร': 'Chumphon',
  'เชียงราย': 'Chiang Rai',
  'เชียงใหม่': 'Chiang Mai',
  'ตรัง': 'Trang',
  'ตราด': 'Trat',
  'ตาก': 'Tak',
  'นครนายก': 'Nakhon Nayok',
  'นครปฐม': 'Nakhon Pathom',
  'นครพนม': 'Nakhon Phanom',
  'นครราชสีมา': 'Nakhon Ratchasima',
  'นครศรีธรรมราช': 'Nakhon Si Thammarat',
  'นครสวรรค์': 'Nakhon Sawan',
  'นนทบุรี': 'Nonthaburi',
  'นราธิวาส': 'Narathiwat',
  'น่าน': 'Nan',
  'บึงกาฬ': 'Bueng Kan',
  'บุรีรัมย์': 'Buriram',
  'ปทุมธานี': 'Pathum Thani',
  'ประจวบคีรีขันธ์': 'Prachuap Khiri Khan',
  'ปราจีนบุรี': 'Prachinburi',
  'ปัตตานี': 'Pattani',
  'พระนครศรีอยุธยา': 'Phra Nakhon Si Ayutthaya',
  'พะเยา': 'Phayao',
  'พังงา': 'Phang Nga',
  'พัทลุง': 'Phatthalung',
  'พิจิตร': 'Phichit',
  'พิษณุโลก': 'Phitsanulok',
  'เพชรบุรี': 'Phetchaburi',
  'เพชรบูรณ์': 'Phetchabun',
  'แพร่': 'Phrae',
  'ภูเก็ต': 'Phuket',
  'มหาสารคาม': 'Maha Sarakham',
  'มุกดาหาร': 'Mukdahan',
  'แม่ฮ่องสอน': 'Mae Hong Son',
  'ยโสธร': 'Yasothon',
  'ยะลา': 'Yala',
  'ร้อยเอ็ด': 'Roi Et',
  'ระนอง': 'Ranong',
  'ระยอง': 'Rayong',
  'ราชบุรี': 'Ratchaburi',
  'ลพบุรี': 'Lopburi',
  'ลำปาง': 'Lampang',
  'ลำพูน': 'Lamphun',
  'เลย': 'Loei',
  'ศรีสะเกษ': 'Sisaket',
  'สกลนคร': 'Sakon Nakhon',
  'สงขลา': 'Songkhla',
  'สตูล': 'Satun',
  'สมุทรปราการ': 'Samut Prakan',
  'สมุทรสงคราม': 'Samut Songkhram',
  'สมุทรสาคร': 'Samut Sakhon',
  'สระแก้ว': 'Sa Kaeo',
  'สระบุรี': 'Saraburi',
  'สิงห์บุรี': 'Sing Buri',
  'สุโขทัย': 'Sukhothai',
  'สุพรรณบุรี': 'Suphan Buri',
  'สุราษฎร์ธานี': 'Surat Thani',
  'สุรินทร์': 'Surin',
  'หนองคาย': 'Nong Khai',
  'หนองบัวลำภู': 'Nong Bua Lamphu',
  'อ่างทอง': 'Ang Thong',
  'อำนาจเจริญ': 'Amnat Charoen',
  'อุดรธานี': 'Udon Thani',
  'อุตรดิตถ์': 'Uttaradit',
  'อุทัยธานี': 'Uthai Thani',
  'อุบลราชธานี': 'Ubon Ratchathani',
};

const Map<String, String> _regionEn = <String, String>{
  'ภาคเหนือ': 'North',
  'ภาคตะวันออกเฉียงเหนือ': 'Northeast',
  'ภาคกลาง': 'Central',
  'ภาคตะวันออก': 'East',
  'ภาคตะวันตก': 'West',
  'ภาคใต้': 'South',
};

/// Display label for a province [value] (Thai canonical) for any [locale]
/// (e.g. from FCM handlers, isolates, or `SharedPreferences` — no [BuildContext]).
String provinceLabelForLocale(Locale locale, String value) {
  if (value.isEmpty) return value;
  return isThaiLocale(locale) ? value : (_provinceEn[value] ?? value);
}

/// Display label for an amphoe [value] (Thai canonical) for any [locale].
///
/// Pass [province] (Thai canonical) whenever possible so English can resolve
/// names that repeat across provinces (e.g. "เมือง…").
String amphoeLabelForLocale(
  Locale locale,
  String value, {
  String? province,
}) {
  if (value.isEmpty) return value;
  if (isThaiLocale(locale)) return value;
  final String p = province?.trim() ?? '';
  if (p.isNotEmpty) {
    final String? en = ThaiAmphoeRepository.amphoeEnglishFor(p, value);
    if (en != null && en.isNotEmpty) return en;
  }
  return value;
}

String regionLabelForLocale(Locale locale, String value) {
  if (value.isEmpty) return value;
  return isThaiLocale(locale) ? value : (_regionEn[value] ?? value);
}

List<String> provincesForRegion(String? region) {
  if (region == null || region.isEmpty) return thaiProvinces;
  return thaiRegionProvinces[region] ?? const <String>[];
}

String? regionForProvince(String? province) {
  if (province == null || province.isEmpty) return null;
  for (final MapEntry<String, List<String>> entry in thaiRegionProvinces.entries) {
    if (entry.value.contains(province)) {
      return entry.key;
    }
  }
  return null;
}

/// One-line location for notifications, deep links, or logs: amphoe, province
/// (same order as listing cards). Empty fields omit gracefully.
String locationSummaryForLocale(
  Locale locale, {
  required String province,
  required String amphoe,
  String emptyPlaceholder = '-',
}) {
  final String p = province.trim();
  final String a = amphoe.trim();
  if (p.isEmpty && a.isEmpty) return emptyPlaceholder;
  if (a.isEmpty) return provinceLabelForLocale(locale, p);
  if (p.isEmpty) return amphoeLabelForLocale(locale, a);
  return '${amphoeLabelForLocale(locale, a, province: p)}, ${provinceLabelForLocale(locale, p)}';
}

/// Prefer in widgets; uses [Localizations.localeOf] (same as [MaterialApp.locale]).
String provinceLabel(BuildContext context, String value) {
  return provinceLabelForLocale(Localizations.localeOf(context), value);
}

/// Prefer in widgets; uses [Localizations.localeOf].
String amphoeLabel(
  BuildContext context,
  String value, {
  String? province,
}) {
  return amphoeLabelForLocale(
    Localizations.localeOf(context),
    value,
    province: province,
  );
}

String regionLabel(BuildContext context, String value) {
  return regionLabelForLocale(Localizations.localeOf(context), value);
}
