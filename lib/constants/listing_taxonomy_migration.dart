import 'listing_categories.dart';

/// One-time migration helpers: old 4 top-level categories → new 6-category taxonomy.
/// Used by [tool/migrate_listings_taxonomy.dart] and safe to call from tests.
class ListingTaxonomyMigration {
  const ListingTaxonomyMigration._();

  static const Map<String, String> _legacyMainToNew = <String, String>{
    'พืชผล': 'พืชผักและผลไม้',
    'ปศุสัตว์': 'สัตว์เลี้ยงและปศุสัตว์',
    'ปัจจัยการผลิต': 'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์',
    'เครื่องจักร': 'เครื่องจักรกลการเกษตร',
  };

  /// Returns `(category, subCategory)` Thai values for Firestore.
  static (String, String) migrateCategorySub({
    required String category,
    required String subCategory,
  }) {
    final String c = category.trim();
    final String s = subCategory.trim();

    if (_legacyMainToNew.containsKey(c)) {
      return _migrateLegacyBranch(c, s);
    }
    if (listingMainCategories.contains(c)) {
      final List<String> subs =
          listingSubCategoriesByCategory[c] ?? const <String>[];
      if (subs.contains(s)) {
        return (c, s);
      }
      if (s.isEmpty && subs.contains('อื่นๆ')) {
        return (c, 'อื่นๆ');
      }
      return (c, subs.contains('อื่นๆ') ? 'อื่นๆ' : subs.first);
    }
    return ('พืชผักและผลไม้', 'อื่นๆ');
  }

  static (String, String) _migrateLegacyBranch(String legacyMain, String sub) {
    switch (legacyMain) {
      case 'พืชผล':
        return _migrateLegacyCrops(sub);
      case 'ปศุสัตว์':
        return _migrateLegacyLivestock(sub);
      case 'ปัจจัยการผลิต':
        return _migrateLegacyInputs(sub);
      case 'เครื่องจักร':
        return _migrateLegacyMachinery(sub);
      default:
        return ('พืชผักและผลไม้', 'อื่นๆ');
    }
  }

  static (String, String) _migrateLegacyCrops(String sub) {
    const String main = 'พืชผักและผลไม้';
    switch (sub) {
      case 'ข้าว':
      case 'ข้าวโพด':
      case 'มันสำปะหลัง':
      case 'อ้อย':
        return (main, 'ข้าวและธัญพืช');
      case 'ผลไม้':
        return (main, 'ผลไม้');
      case 'ผัก':
        return (main, 'ผัก');
      case 'เห็ด':
        return (main, 'เห็ด');
      case 'พืชสมุนไพร':
        return (main, 'อื่นๆ');
      case 'เมล็ดพันธุ์':
        return ('ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์', 'เมล็ดพันธุ์และกล้าไม้');
      case 'อื่นๆ':
        return (main, 'อื่นๆ');
      default:
        return (main, 'อื่นๆ');
    }
  }

  static (String, String) _migrateLegacyLivestock(String sub) {
    const String main = 'สัตว์เลี้ยงและปศุสัตว์';
    switch (sub) {
      case 'โคเนื้อ':
      case 'โคนม':
      case 'ควาย':
        return (main, 'โคและควาย');
      case 'สุกร':
        return (main, 'สุกร');
      case 'ไก่':
      case 'เป็ด':
        return (main, 'สัตว์ปีก');
      case 'แพะ':
      case 'แกะ':
        return (main, 'แพะและแกะ');
      case 'อื่นๆ':
        return (main, 'อื่นๆ');
      default:
        return (main, 'อื่นๆ');
    }
  }

  static (String, String) _migrateLegacyInputs(String sub) {
    const String main = 'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์';
    switch (sub) {
      case 'ปุ๋ย':
        return (main, 'ปุ๋ย');
      case 'ยาปราบศัตรูพืช':
        return (main, 'อื่นๆ');
      case 'อาหารสัตว์':
        return (main, 'อาหารสัตว์');
      case 'เมล็ดพันธุ์':
        return (main, 'เมล็ดพันธุ์และกล้าไม้');
      case 'ดินและวัสดุปลูก':
        return (main, 'อื่นๆ');
      case 'อื่นๆ':
        return (main, 'อื่นๆ');
      default:
        return (main, 'อื่นๆ');
    }
  }

  static (String, String) _migrateLegacyMachinery(String sub) {
    const String mainMach = 'เครื่องจักรกลการเกษตร';
    switch (sub) {
      case 'รถไถ':
        return (mainMach, 'รถไถและเครื่องพรวนดิน');
      case 'เครื่องสีข้าว':
        return (mainMach, 'เครื่องเก็บเกี่ยว');
      case 'เครื่องพ่นยา':
        return (mainMach, 'โดรนและเครื่องพ่น');
      case 'เครื่องตัดหญ้า':
        return (mainMach, 'อื่นๆ');
      case 'รถบรรทุกการเกษตร':
        return ('ที่ดินและบริการ', 'ขนส่ง');
      case 'อื่นๆ':
        return (mainMach, 'อื่นๆ');
      default:
        return (mainMach, 'อื่นๆ');
    }
  }
}
