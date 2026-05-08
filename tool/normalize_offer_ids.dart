// Normalizes Firestore offer documents so seller inbox queries work reliably.
//
// What it fixes:
// - Trims stray whitespace around buyerId / sellerId fields.
// - Optionally backfills missing buyerId/sellerId from the doc id / listing doc.
//
// Run from the project root:
//   flutter pub get
//   dart run tool/normalize_offer_ids.dart
//
// Requires [DefaultFirebaseOptions] for your OS.

import 'package:agrithai/firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final FirebaseFirestore db = FirebaseFirestore.instance;

  // Reads all offer docs via collection group. This requires your rules to allow
  // the running account to read them (typically run as admin / trusted environment).
  final QuerySnapshot<Map<String, dynamic>> snap =
      await db.collectionGroup('offers').get();

  WriteBatch batch = db.batch();
  int ops = 0;
  int updated = 0;

  for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
    final Map<String, dynamic> data = doc.data();
    final String listingId = doc.reference.parent.parent?.id ?? '';

    final String buyerIdRaw = (data['buyerId'] as String?) ?? '';
    final String sellerIdRaw = (data['sellerId'] as String?) ?? '';

    final String buyerId = buyerIdRaw.trim();
    String sellerId = sellerIdRaw.trim();

    // Offer canonical doc id is buyer uid in this app.
    final bool buyerBackfillNeeded = buyerId.isEmpty;
    final bool sellerBackfillNeeded = sellerId.isEmpty;

    if (sellerBackfillNeeded && listingId.isNotEmpty) {
      try {
        final DocumentSnapshot<Map<String, dynamic>> listing =
            await db.collection('listings').doc(listingId).get();
        final String fromListing =
            ((listing.data()?['sellerId'] as String?) ?? '').trim();
        if (fromListing.isNotEmpty) sellerId = fromListing;
      } catch (_) {}
    }

    final Map<String, dynamic> patch = <String, dynamic>{};
    if (buyerBackfillNeeded && doc.id.trim().isNotEmpty) {
      patch['buyerId'] = doc.id.trim();
    } else if (buyerId != buyerIdRaw) {
      patch['buyerId'] = buyerId;
    }
    if (sellerId.isNotEmpty && sellerId != sellerIdRaw) {
      patch['sellerId'] = sellerId;
    }

    if (patch.isEmpty) continue;

    batch.update(doc.reference, patch);
    updated++;
    ops++;

    if (ops >= 450) {
      await batch.commit();
      batch = db.batch();
      ops = 0;
    }
  }

  if (ops > 0) {
    await batch.commit();
  }

  // ignore: avoid_print
  print('normalize_offer_ids: scanned ${snap.docs.length}, updated $updated');
}

