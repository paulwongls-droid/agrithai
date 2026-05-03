// Migrates Firestore `listings` from the legacy 4 main categories to the new 6.
//
// Run from the project root:
//   flutter pub get
//   dart run tool/migrate_listings_taxonomy.dart
//
// Requires [DefaultFirebaseOptions] for your OS (e.g. Windows/Android emulator host).
// Uses batched writes (max 500 operations per batch).

import 'package:agrithai/constants/listing_categories.dart';
import 'package:agrithai/constants/listing_taxonomy_migration.dart';
import 'package:agrithai/firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final FirebaseFirestore db = FirebaseFirestore.instance;
  final QuerySnapshot<Map<String, dynamic>> snap =
      await db.collection('listings').get();

  WriteBatch batch = db.batch();
  int batchOps = 0;
  int docsUpdated = 0;

  for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
    final Map<String, dynamic> data = doc.data();
    final String category = (data['category'] as String?)?.trim() ?? '';
    final String subCategory = (data['subCategory'] as String?)?.trim() ?? '';

    final (String newCat, String newSub) =
        ListingTaxonomyMigration.migrateCategorySub(
      category: category,
      subCategory: subCategory,
    );

    final String oldPu = (data['priceUnit'] as String?)?.trim() ?? '';
    final String coercedPu = coercePriceUnitForCategory(newCat, oldPu);

    final bool catChanged = newCat != category;
    final bool subChanged = newSub != subCategory;
    final bool puChanged = coercedPu != oldPu;

    if (!catChanged && !subChanged && !puChanged) {
      continue;
    }

    final Map<String, dynamic> patch = <String, dynamic>{};
    if (catChanged) {
      patch['category'] = newCat;
    }
    if (subChanged) {
      patch['subCategory'] = newSub;
    }
    if (puChanged) {
      patch['priceUnit'] = coercedPu;
    }

    batch.update(doc.reference, patch);
    batchOps++;
    docsUpdated++;

    if (batchOps >= 500) {
      await batch.commit();
      batch = db.batch();
      batchOps = 0;
    }
  }

  if (batchOps > 0) {
    await batch.commit();
  }

  // ignore: avoid_print
  print('migrate_listings_taxonomy: scanned ${snap.docs.length} docs, '
      'updated $docsUpdated.');
}
