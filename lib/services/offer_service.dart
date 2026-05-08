import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/offer_model.dart';
import 'offer_create_result.dart';

class OfferService {
  OfferService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _listings =>
      _firestore.collection('listings');

  CollectionReference<Map<String, dynamic>> _offersRef(String listingId) =>
      _listings.doc(listingId).collection('offers');

  /// Canonical path: one document per buyer per listing (`offerId == buyerId`).
  DocumentReference<Map<String, dynamic>> _buyerSlot(
    String listingId,
    String buyerId,
  ) => _offersRef(listingId).doc(buyerId);

  Timestamp _expiresAtFromNow() {
    final DateTime t = DateTime.now().add(
      const Duration(days: OfferModel.activePendingDays),
    );
    return Timestamp.fromDate(t);
  }

  /// Single-field `buyerId` query only. Composite `buyerId`+`sellerId` queries are
  /// rejected by Firestore security rule evaluation (OR across buyer/seller fields).
  /// Filter [sellerId] client-side.
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  _offerDocsBuyerAndSeller({
    required String listingId,
    required String buyerId,
    required String sellerId,
  }) async {
    final String l = listingId.trim();
    final String b = buyerId.trim();
    final String s = sellerId.trim();
    final QuerySnapshot<Map<String, dynamic>> broad = await _offersRef(l)
        .where('buyerId', isEqualTo: b)
        .get();
    return broad.docs
        .where((QueryDocumentSnapshot<Map<String, dynamic>> d) {
          final String sid = ((d.data()['sellerId'] as String?) ?? '').trim();
          return sid == s;
        })
        .toList();
  }

  /// Pre‑migration random IDs left orphan pending docs alongside canonical
  /// `offers/{buyerUid}`. Cancelling those ghosts frees send-capacity for farmers.
  Future<void> _cancelLegacyPendingOffers({
    required String listingId,
    required String buyerId,
    required String sellerId,
  }) async {
    final String l = listingId.trim();
    final String b = buyerId.trim();
    final String s = sellerId.trim();
    if (l.isEmpty || b.isEmpty || s.isEmpty) return;
    try {
      final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs =
          await _offerDocsBuyerAndSeller(
        listingId: l,
        buyerId: b,
        sellerId: s,
      );
      WriteBatch batch = _firestore.batch();
      int ops = 0;
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in docs) {
        if (doc.id == b) continue;
        final Map<String, dynamic> data = doc.data();
        final String st = ((data['status'] as String?) ?? '').trim();
        // Blank status matches legacy corrupt docs (model treats as pending).
        if (st.isNotEmpty && st != 'pending') continue;
        batch.update(doc.reference, <String, dynamic>{
          'status': 'cancelled',
          'respondedAt': FieldValue.serverTimestamp(),
        });
        ops++;
        if (ops >= 400) {
          await batch.commit();
          batch = _firestore.batch();
          ops = 0;
        }
      }
      if (ops > 0) {
        await batch.commit();
      }
    } catch (_) {}
  }

  /// Live offers for [listingId] visible to the listing seller.
  ///
  /// Uses `collectionGroup('offers')` with `where('sellerId')` so Firestore `list`
  /// evaluation can satisfy rules that grant read when
  /// `request.auth.uid == resource.data.sellerId`.
  ///
  /// We filter [listingId] client-side to keep reads reliable across rule
  /// evaluators (some Android builds intermittently denied subcollection list even
  /// with the same where-clause).
  Stream<List<OfferModel>> watchOffers({
    required String listingId,
    required String sellerId,
    int limit = 50,
  }) {
    final String l = listingId.trim();
    final String s = sellerId.trim();
    if (l.isEmpty || s.isEmpty) {
      return Stream<List<OfferModel>>.value(const <OfferModel>[]);
    }
    try {
      // Avoid `orderBy('createdAt')`: Firestore omits docs missing that field, so
      // legacy/partial writes never appeared in seller/buyer UIs. Fetch a cap, sort
      // client-side, then trim to [limit].
      final int fetchCap = limit > 500 ? limit : 500;
      return _firestore
          .collectionGroup('offers')
          .where('sellerId', isEqualTo: s)
          .limit(fetchCap)
          .snapshots()
          .map((snapshot) {
        final List<OfferModel> rows = snapshot.docs
            .whereType<QueryDocumentSnapshot<Map<String, dynamic>>>()
            .map(OfferModel.fromCollectionGroupDocument)
            .where((o) => o.listingId == l)
            .toList();
        rows.sort(OfferModel.compareNewestFirst);
        if (rows.length <= limit) return rows;
        return rows.sublist(0, limit);
      });
    } catch (_) {
      return Stream<List<OfferModel>>.value(const <OfferModel>[]);
    }
  }

  /// Latest offer from this buyer on this listing.
  ///
  /// Uses the canonical doc `offers/{buyerId}` only. Firestore security rules
  /// reliably allow [DocumentReference.snapshots] here (including when the doc is
  /// missing). Collection `where('buyerId')` listeners often fail `list` checks
  /// with the same rules, which broke the negotiable UI for buyers.
  ///
  /// Legacy offers stored only under random document ids are not shown until
  /// migrated or superseded; [createOffer] and [_cancelLegacyPendingOffers]
  /// still reconcile server-side.
  Stream<OfferModel?> watchMyLatestOffer({
    required String listingId,
    required String buyerId,
  }) {
    final String l = listingId.trim();
    final String b = buyerId.trim();
    if (l.isEmpty || b.isEmpty) {
      return Stream<OfferModel?>.value(null);
    }
    try {
      return _buyerSlot(l, b).snapshots().map(
        (DocumentSnapshot<Map<String, dynamic>> doc) {
          if (!doc.exists || doc.data() == null) return null;
          return OfferModel.fromDocument(doc, listingId: l);
        },
      );
    } catch (_) {
      return Stream<OfferModel?>.value(null);
    }
  }

  /// Whether this buyer may place or renew an offer on this listing.
  ///
  /// Returns `false` when blocked (pending non‑stale or accepted). Returns `true`
  /// when allowed. Throws [FirebaseException] if Firestore fails (caller maps UX).
  ///
  /// Evaluates the canonical doc [`offers/{buyerId}`] first so logic matches
  /// [watchMyLatestOffer]. Legacy random doc ids are loaded via
  /// [_offerDocsBuyerAndSeller].
  Future<bool> buyerCanCreateOffer({
    required String listingId,
    required String buyerId,
    required String sellerId,
  }) async {
    final String l = listingId.trim();
    final String b = buyerId.trim();
    final String s = sellerId.trim();
    if (l.isEmpty || b.isEmpty || s.isEmpty) return false;

    bool canonicalBlocks(OfferModel o) {
      if (o.status == 'accepted') return true;
      if (o.status == 'pending' && !o.isStalePending) return true;
      return false;
    }

    final DocumentSnapshot<Map<String, dynamic>> canon = await _buyerSlot(l, b).get();
    if (canon.exists && canon.data() != null) {
      final OfferModel o = OfferModel.fromDocument(canon, listingId: l);
      if (canonicalBlocks(o)) return false;
    }

    final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs =
        await _offerDocsBuyerAndSeller(
      listingId: l,
      buyerId: b,
      sellerId: s,
    );
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in docs) {
      if (doc.id == b) continue;
      final OfferModel o = OfferModel.fromDocument(doc, listingId: l);
      if (o.status == 'accepted') return false;
      if (o.status != 'pending') continue;
      if (!o.isStalePending) return false;
    }
    return true;
  }

  Future<OfferCreateResult> createOffer({
    required String listingId,
    required String buyerId,
    required String sellerId,
    required double amount,
    String conversationId = '',
  }) async {
    final String l = listingId.trim();
    final String b = buyerId.trim();
    final String s = sellerId.trim();
    if (l.isEmpty || b.isEmpty || s.isEmpty) {
      return OfferCreateResult.failure(OfferCreateFailureKind.unknown);
    }
    if (amount <= 0) {
      return OfferCreateResult.failure(OfferCreateFailureKind.unknown);
    }

    await _cancelLegacyPendingOffers(listingId: l, buyerId: b, sellerId: s);
    final bool can;
    try {
      can = await buyerCanCreateOffer(
        listingId: l,
        buyerId: b,
        sellerId: s,
      );
    } on FirebaseException catch (e) {
      final OfferCreateFailureKind kind = switch (e.code) {
        'permission-denied' => OfferCreateFailureKind.permissionDenied,
        'unavailable' => OfferCreateFailureKind.unavailable,
        'deadline-exceeded' => OfferCreateFailureKind.unavailable,
        _ => OfferCreateFailureKind.unknown,
      };
      return OfferCreateResult.failure(
        kind,
        '[checkOffers] ${e.message}',
      );
    }
    if (!can) {
      return OfferCreateResult.failure(OfferCreateFailureKind.blockedActiveOffer);
    }

    final DocumentReference<Map<String, dynamic>> ref = _buyerSlot(l, b);
    final Timestamp expiresAt = _expiresAtFromNow();

    try {
      await _firestore.runTransaction((transaction) async {
        final DocumentSnapshot<Map<String, dynamic>> snap =
            await transaction.get(ref);
        final Map<String, dynamic> payload = <String, dynamic>{
          'buyerId': b,
          'sellerId': s,
          'amount': amount,
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
          'respondedAt': null,
          'expiresAt': expiresAt,
          'transactionId': '',
          'conversationId': conversationId.trim(),
        };

        if (!snap.exists) {
          transaction.set(ref, payload);
          return;
        }

        final OfferModel existing = OfferModel.fromDocument(snap, listingId: l);
        if (existing.blocksBuyerNewOffer) {
          throw StateError('blocked');
        }
        transaction.update(ref, payload);
      });

      return OfferCreateResult.success(b);
    } on StateError {
      return OfferCreateResult.failure(OfferCreateFailureKind.blockedActiveOffer);
    } on FirebaseException catch (e) {
      final OfferCreateFailureKind kind = switch (e.code) {
        'permission-denied' => OfferCreateFailureKind.permissionDenied,
        'unavailable' => OfferCreateFailureKind.unavailable,
        'deadline-exceeded' => OfferCreateFailureKind.unavailable,
        _ => OfferCreateFailureKind.unknown,
      };
      return OfferCreateResult.failure(
        kind,
        '[writeOffer] ${e.message}',
      );
    } catch (e) {
      return OfferCreateResult.failure(
        OfferCreateFailureKind.unknown,
        e.toString(),
      );
    }
  }

  Future<void> sellerRespond({
    required String listingId,
    required String offerId,
    required String status, // accepted | declined
    String transactionId = '',
  }) async {
    if (listingId.trim().isEmpty) return;
    if (offerId.trim().isEmpty) return;
    final String s = status.trim();
    if (s != 'accepted' && s != 'declined') return;

    await _offersRef(listingId).doc(offerId).update(<String, dynamic>{
      'status': s,
      'respondedAt': FieldValue.serverTimestamp(),
      if (transactionId.trim().isNotEmpty) 'transactionId': transactionId.trim(),
    });
  }

  Future<void> buyerCancel({
    required String listingId,
    required String offerId,
  }) async {
    final String l = listingId.trim();
    final String oid = offerId.trim();
    if (l.isEmpty || oid.isEmpty) return;
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _offersRef(l).doc(oid).get();
    if (!doc.exists || doc.data() == null) return;
    final String buyerFromDoc =
        ((doc.data()!['buyerId'] as String?) ?? '').trim();
    final String sellerFromDoc =
        ((doc.data()!['sellerId'] as String?) ?? '').trim();
    await doc.reference.update(<String, dynamic>{
      'status': 'cancelled',
      'respondedAt': FieldValue.serverTimestamp(),
    });
    if (buyerFromDoc.isNotEmpty && sellerFromDoc.isNotEmpty) {
      await _cancelLegacyPendingOffers(
        listingId: l,
        buyerId: buyerFromDoc,
        sellerId: sellerFromDoc,
      );
    }
  }

  /// Marks a stale pending offer as `expired` (optional tidy-up; rules enforce timing).
  Future<void> buyerMarkExpiredIfStale({
    required String listingId,
    required String offerId,
  }) async {
    if (listingId.trim().isEmpty) return;
    if (offerId.trim().isEmpty) return;
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _offersRef(listingId).doc(offerId).get();
    if (!doc.exists || doc.data() == null) return;
    final OfferModel o = OfferModel.fromDocument(doc, listingId: listingId);
    if (o.status != 'pending' || !o.isStalePending) return;
    try {
      await _offersRef(listingId).doc(offerId).update(<String, dynamic>{
        'status': 'expired',
        'respondedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }
}
