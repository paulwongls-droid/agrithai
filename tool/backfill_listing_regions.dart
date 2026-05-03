// Backfills Firestore `listings` with a `region` field (Thai key from [thaiRegions])
// derived from each document's `province`, using [regionForProvince].
//
// Run from the project root:
//   flutter pub get
//   dart run tool/backfill_listing_regions.dart
//
// Dry run (no writes, prints planned changes only):
//   dart run tool/backfill_listing_regions.dart --dry-run
//
// Uses the same Firebase options as the app; writes obey Firestore security rules.
// For unrestricted admin access, run with a service account via Firebase Admin SDK instead.

import 'package:agrithai/constants/thai_provinces.dart';
import 'package:agrithai/firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

Future<void> main(List<String> args) async {
  final bool dryRun = args.contains('--dry-run');

  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final FirebaseFirestore db = FirebaseFirestore.instance;
  final QuerySnapshot<Map<String, dynamic>> snap =
      await db.collection('listings').get();

  int docsWouldUpdate = 0;
  int docsSkipped = 0;

  if (dryRun) {
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Map<String, dynamic> data = doc.data();
      final String province = (data['province'] as String?)?.trim() ?? '';
      final String stored = (data['region'] as String?)?.trim() ?? '';
      final String computed = regionForProvince(province) ?? '';

      if (computed == stored) {
        docsSkipped++;
        continue;
      }
      docsWouldUpdate++;
      // ignore: avoid_print
      print(
        '[dry-run] update ${doc.id}: '
        'province="$province" region "$stored" -> "$computed"',
      );
    }
  } else {
    WriteBatch batch = db.batch();
    int batchOps = 0;

    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Map<String, dynamic> data = doc.data();
      final String province = (data['province'] as String?)?.trim() ?? '';
      final String stored = (data['region'] as String?)?.trim() ?? '';
      final String computed = regionForProvince(province) ?? '';

      if (computed == stored) {
        docsSkipped++;
        continue;
      }

      docsWouldUpdate++;
      // ignore: avoid_print
      print(
        'update ${doc.id}: '
        'province="$province" region "$stored" -> "$computed"',
      );

      batch.update(doc.reference, <String, dynamic>{'region': computed});
      batchOps++;

      if (batchOps >= 500) {
        await batch.commit();
        batch = db.batch();
        batchOps = 0;
      }
    }

    if (batchOps > 0) {
      await batch.commit();
    }
  }

  // ignore: avoid_print
  print(
    'backfill_listing_regions: scanned ${snap.docs.length} docs, '
    'would update $docsWouldUpdate, unchanged $docsSkipped.'
    '${dryRun ? " (dry run — no writes committed)" : ""}',
  );
}
