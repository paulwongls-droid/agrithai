import 'package:flutter/widgets.dart';

import '../l10n/app_text.dart';

// ---------------------------------------------------------------------------
// Marketplace taxonomy — Thai strings are stored in Firestore / filters.
// English UI uses [categoryLabel] / [subCategoryLabel] with maps below.
// Legacy keys (4 old main categories + their subs) kept for existing data.
// ---------------------------------------------------------------------------

/// Thai label stored in Firestore as [ListingModel.priceUnit]; unlocks in-app offers.
const String negotiablePriceUnitThai = 'บาท ต่อรอง';

/// Treats any Unicode whitespace run like a normal space (matches Firestore rules).
bool isNegotiablePriceUnit(String? unit) {
  if (unit == null) return false;
  final String normalized =
      unit.trim().replaceAll(RegExp(r'\s+'), ' ');
  return normalized == negotiablePriceUnitThai;
}

/// Buyer offers on negotiable listings must be at least this fraction of [ListingModel.price].
const double negotiableMinimumOfferFraction = 0.8;

/// Main listing categories (home chips + create listing).
const List<String> listingMainCategories = <String>[
  'สัตว์เลี้ยงและปศุสัตว์',
  'ปลาและสัตว์น้ำ',
  'พืชผักและผลไม้',
  'เครื่องจักรกลการเกษตร',
  'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์',
  'ที่ดินและบริการ',
];

/// Subcategories keyed by main category (Thai labels).
const Map<String, List<String>> listingSubCategoriesByCategory =
    <String, List<String>>{
      'สัตว์เลี้ยงและปศุสัตว์': <String>[
        'โคและควาย',
        'สัตว์ปีก',
        'สุกร',
        'แพะและแกะ',
        'แมลงเศรษฐกิจ',
        'อื่นๆ',
      ],
      'ปลาและสัตว์น้ำ': <String>[
        'ปลาน้ำจืด',
        'กุ้งและปู',
        'กบและปลาไหล',
        'หอยและสังข์',
        'อื่นๆ',
      ],
      'พืชผักและผลไม้': <String>[
        'ข้าวและธัญพืช',
        'ผลไม้',
        'ผัก',
        'เห็ด',
        'ไม้และพืชใหญ่',
        'อื่นๆ',
      ],
      'เครื่องจักรกลการเกษตร': <String>[
        'รถไถและเครื่องพรวนดิน',
        'เครื่องเก็บเกี่ยว',
        'เครื่องสูบน้ำ',
        'โดรนและเครื่องพ่น',
        'อื่นๆ',
      ],
      'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์': <String>[
        'ปุ๋ย',
        'อาหารสัตว์',
        'เมล็ดพันธุ์และกล้าไม้',
        'ยาสัตว์และอาหารเสริม',
        'อื่นๆ',
      ],
      'ที่ดินและบริการ': <String>[
        'ที่ดินซื้อขายเช่า',
        'ขนส่ง',
        'งานรับจ้างการเกษตร',
        'อื่นๆ',
      ],
      // --- Legacy (listings created before taxonomy update) ---
      'พืชผล': <String>[
        'ข้าว',
        'ข้าวโพด',
        'มันสำปะหลัง',
        'อ้อย',
        'ผลไม้',
        'ผัก',
        'พืชสมุนไพร',
        'เมล็ดพันธุ์',
        'อื่นๆ',
      ],
      'ปศุสัตว์': <String>[
        'โคเนื้อ',
        'โคนม',
        'ควาย',
        'สุกร',
        'ไก่',
        'เป็ด',
        'แพะ',
        'แกะ',
        'อื่นๆ',
      ],
      'ปัจจัยการผลิต': <String>[
        'ปุ๋ย',
        'ยาปราบศัตรูพืช',
        'อาหารสัตว์',
        'เมล็ดพันธุ์',
        'ดินและวัสดุปลูก',
        'อื่นๆ',
      ],
      'เครื่องจักร': <String>[
        'รถไถ',
        'เครื่องสีข้าว',
        'เครื่องพ่นยา',
        'เครื่องตัดหญ้า',
        'รถบรรทุกการเกษตร',
        'อื่นๆ',
      ],
    };

/// Price is in baht; unit describes how the price applies — varies by category.
const Map<String, List<String>> listingPriceUnitsByCategory =
    <String, List<String>>{
      'สัตว์เลี้ยงและปศุสัตว์': <String>[
        'บาท ต่อตัว',
        'บาท ต่อกิโลกรัม',
        'บาท ต่อล็อต',
      ],
      'ปลาและสัตว์น้ำ': <String>[
        'บาท ต่อกิโลกรัม',
        'บาท ต่อชิ้น',
        'บาท ต่อล็อต',
      ],
      'พืชผักและผลไม้': <String>[
        'บาท ต่อกิโลกรัม',
        'บาท ต่อตัน',
        'บาท ต่อล็อต',
      ],
      'เครื่องจักรกลการเกษตร': <String>[
        'บาท ต่อชิ้น',
        'บาท ต่อล็อต',
      ],
      'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์': <String>[
        'บาท ต่อกิโลกรัม',
        'บาท ต่อถุง',
        'บาท ต่อล็อต',
      ],
      'ที่ดินและบริการ': <String>[
        'บาท ต่อไร่',
        'บาท ต่อตารางวา',
        'บาท ต่องาน',
        'บาท ต่อล็อต',
      ],
    };

/// Every distinct price unit (legacy edits + migration helpers).
final List<String> allListingPriceUnits = List<String>.unmodifiable(() {
  final Set<String> seen = <String>{};
  final List<String> out = <String>[];
  for (final String main in listingMainCategories) {
    for (final String u in listingPriceUnitsByCategory[main]!) {
      if (seen.add(u)) {
        out.add(u);
      }
    }
  }
  return out;
}());

/// Units shown for [category]. Unknown / legacy mains get [allListingPriceUnits].
List<String> priceUnitsForCategory(String? category) {
  final String? c = category?.trim();
  if (c == null || c.isEmpty) {
    return listingPriceUnitsByCategory[listingMainCategories.first]!;
  }
  final List<String>? forMain = listingPriceUnitsByCategory[c];
  if (forMain != null) {
    return forMain;
  }
  return allListingPriceUnits;
}

/// Picks [current] if allowed for [category], otherwise first allowed unit.
String coercePriceUnitForCategory(String? category, String? current) {
  final List<String> units = priceUnitsForCategory(category);
  final String trimmed = current?.trim() ?? '';
  if (trimmed.isNotEmpty && units.contains(trimmed)) {
    return trimmed;
  }
  return units.first;
}

const List<String> listingQuantityUnits = <String>[
  'กิโลกรัม',
  'ตัน',
  'ตัว',
  'ชิ้น',
  'ถุง',
];

/// Dropdown-only value; the saved [ListingModel.quantityUnit] is the text the
/// user types (e.g. ตร.ม. วิ่ง, per linear m).
const String listingQuantityUnitCustomChoice = 'อื่นๆ — ระบุเอง';

bool isListingQuantityUnitCustomChoice(String? unit) =>
    unit != null && unit.trim() == listingQuantityUnitCustomChoice;

/// Values for the quantity-unit dropdown (preset units + [listingQuantityUnitCustomChoice]).
List<String> listingQuantityUnitDropdownValues() {
  return <String>[...listingQuantityUnits, listingQuantityUnitCustomChoice];
}

enum ListingUnitKind { weight, count, area, lot, unknown }

ListingUnitKind unitKindForPriceUnit(String? priceUnit) {
  final String u = priceUnit?.trim() ?? '';
  if (u.isEmpty) return ListingUnitKind.unknown;
  if (isNegotiablePriceUnit(u)) return ListingUnitKind.unknown;
  if (u.contains('กิโลกรัม') || u.contains('ตัน')) return ListingUnitKind.weight;
  if (u.contains('ตัว') || u.contains('ชิ้น') || u.contains('ถุง')) {
    return ListingUnitKind.count;
  }
  if (u.contains('ไร่') || u.contains('ตารางวา') || u.contains('งาน')) {
    return ListingUnitKind.area;
  }
  if (u.contains('ล็อต')) return ListingUnitKind.lot;
  return ListingUnitKind.unknown;
}

ListingUnitKind unitKindForQuantityUnit(String? quantityUnit) {
  final String u = quantityUnit?.trim() ?? '';
  if (u.isEmpty) return ListingUnitKind.unknown;
  if (u == 'กิโลกรัม' || u == 'ตัน') return ListingUnitKind.weight;
  if (u == 'ตัว' || u == 'ชิ้น' || u == 'ถุง') return ListingUnitKind.count;
  // Custom units are not supported for auto-deduct validation.
  return ListingUnitKind.unknown;
}

List<String> subCategoriesForCategory(String? category) {
  if (category == null || category.isEmpty) {
    return const <String>[];
  }
  return listingSubCategoriesByCategory[category] ?? const <String>[];
}

const Map<String, String> _categoryEn = <String, String>{
  'ทั้งหมด': 'All',
  // New taxonomy
  'สัตว์เลี้ยงและปศุสัตว์': 'Animals & Livestock',
  'ปลาและสัตว์น้ำ': 'Fish & Water Animals',
  'พืชผักและผลไม้': 'Crops, Fruits & Vegetables',
  'เครื่องจักรกลการเกษตร': 'Farm Machinery',
  'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์': 'Fertilizers, Feed & Seeds',
  'ที่ดินและบริการ': 'Land & Services',
  // Legacy main categories
  'พืชผล': 'Crops (legacy)',
  'ปศุสัตว์': 'Livestock (legacy)',
  'ปัจจัยการผลิต': 'Farm inputs (legacy)',
  'เครื่องจักร': 'Machinery (legacy)',
};

const Map<String, String> _subCategoryEn = <String, String>{
  // --- New: Animals & Livestock ---
  'โคและควาย': 'Cows & Buffalo',
  'สัตว์ปีก': 'Poultry',
  'สุกร': 'Pigs',
  'แพะและแกะ': 'Goats & Sheep',
  'แมลงเศรษฐกิจ': 'Insects',
  // --- New: Fish & Water ---
  'ปลาน้ำจืด': 'Freshwater Fish',
  'กุ้งและปู': 'Shrimp & Crabs',
  'กบและปลาไหล': 'Frogs & Eels',
  'หอยและสังข์': 'Shellfish',
  // --- New: Crops ---
  'ข้าวและธัญพืช': 'Rice & Grains',
  'ไม้และพืชใหญ่': 'Trees & Wood',
  // --- New: Machinery ---
  'รถไถและเครื่องพรวนดิน': 'Tractors & Tillers',
  'เครื่องเก็บเกี่ยว': 'Harvesters',
  'เครื่องสูบน้ำ': 'Water Pumps',
  'โดรนและเครื่องพ่น': 'Drones & Sprayers',
  // --- New: Inputs ---
  'เมล็ดพันธุ์และกล้าไม้': 'Seeds & Seedlings',
  'ยาสัตว์และอาหารเสริม': 'Animal Medicine',
  // --- New: Land & services ---
  'ที่ดินซื้อขายเช่า': 'Land for Sale/Rent',
  'ขนส่ง': 'Transport',
  'งานรับจ้างการเกษตร': 'Contract Work',
  // --- Shared / legacy ---
  'อื่นๆ': 'Other',
  'ข้าว': 'Rice',
  'ข้าวโพด': 'Corn',
  'มันสำปะหลัง': 'Cassava',
  'อ้อย': 'Sugarcane',
  'ผลไม้': 'Fruits',
  'ผัก': 'Vegetables',
  'พืชสมุนไพร': 'Herbs',
  'เมล็ดพันธุ์': 'Seeds',
  'โคเนื้อ': 'Beef Cattle',
  'โคนม': 'Dairy Cattle',
  'ควาย': 'Buffalo',
  'ไก่': 'Chicken',
  'เป็ด': 'Duck',
  'แพะ': 'Goat',
  'แกะ': 'Sheep',
  'ปุ๋ย': 'Fertilizer',
  'ยาปราบศัตรูพืช': 'Pesticides',
  'อาหารสัตว์': 'Animal Feed',
  'ดินและวัสดุปลูก': 'Soil & Growing Media',
  'รถไถ': 'Tractor',
  'เครื่องสีข้าว': 'Rice Mill Machine',
  'เครื่องพ่นยา': 'Sprayer',
  'เครื่องตัดหญ้า': 'Grass Cutter',
  'รถบรรทุกการเกษตร': 'Farm Truck',
  'เห็ด': 'Mushrooms',
};

const Map<String, String> _priceUnitEn = <String, String>{
  'บาท ต่อกิโลกรัม': 'THB per kg',
  'บาท ต่อชิ้น': 'THB per piece',
  'บาท ต่อล็อต': 'THB per lot',
  negotiablePriceUnitThai: 'Negotiable',
  'บาท ต่อตัว': 'THB per head',
  'บาท ต่อตัน': 'THB per ton',
  'บาท ต่อถุง': 'THB per bag',
  'บาท ต่อไร่': 'THB per rai',
  'บาท ต่อตารางวา': 'THB per sq. wa',
  'บาท ต่องาน': 'THB per job',
};

const Map<String, String> _quantityUnitEn = <String, String>{
  'กิโลกรัม': 'kg',
  'ตัน': 'ton',
  'ตัว': 'head',
  'ชิ้น': 'piece',
  'ถุง': 'bag',
  listingQuantityUnitCustomChoice: 'Other (type unit)',
};

String categoryLabel(BuildContext context, String value) {
  return AppText.t(context, value, _categoryEn[value] ?? value);
}

String subCategoryLabel(BuildContext context, String value) {
  return AppText.t(context, value, _subCategoryEn[value] ?? value);
}

String priceUnitLabel(BuildContext context, String value) {
  return AppText.t(context, value, _priceUnitEn[value] ?? value);
}

String quantityUnitLabel(BuildContext context, String value) {
  return AppText.t(context, value, _quantityUnitEn[value] ?? value);
}
