import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/transaction_model.dart';
import '../models/transaction_review_model.dart';
import 'auth_service.dart';

class TransactionService {
  TransactionService({FirebaseFirestore? firestore, AuthService? authService})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _authService = authService ?? AuthService(firestore: firestore);

  final FirebaseFirestore _firestore;
  final AuthService _authService;

  /// Sentinel id used when a sale is marked manually (no known counterparty).
  static const String manualPartyId = 'manual';

  CollectionReference<Map<String, dynamic>> get _transactions =>
      _firestore.collection('transactions');

  DocumentReference<Map<String, dynamic>> _txRef(String transactionId) =>
      _transactions.doc(transactionId);

  CollectionReference<Map<String, dynamic>> _reviewsRef(String transactionId) =>
      _txRef(transactionId).collection('reviews');

  Stream<TransactionModel?> watchTransaction(String transactionId) {
    try {
      return _txRef(transactionId).snapshots().map((doc) {
        if (!doc.exists) return null;
        return TransactionModel.fromDocument(doc);
      });
    } catch (_) {
      return Stream<TransactionModel?>.value(null);
    }
  }

  Stream<List<TransactionModel>> watchMyTransactionsAsSeller(
    String sellerId, {
    int limit = 200,
  }) {
    final String s = sellerId.trim();
    if (s.isEmpty) {
      return Stream<List<TransactionModel>>.value(const <TransactionModel>[]);
    }
    try {
      return _transactions
          .where('sellerId', isEqualTo: s)
          .limit(limit)
          .snapshots()
          .map((snapshot) {
        final List<TransactionModel> out =
            snapshot.docs.map(TransactionModel.fromDocument).toList();
        out.sort((a, b) {
          final int ta = a.updatedAt?.millisecondsSinceEpoch ??
              a.createdAt?.millisecondsSinceEpoch ??
              0;
          final int tb = b.updatedAt?.millisecondsSinceEpoch ??
              b.createdAt?.millisecondsSinceEpoch ??
              0;
          return tb.compareTo(ta);
        });
        return out;
      });
    } catch (_) {
      return Stream<List<TransactionModel>>.value(const <TransactionModel>[]);
    }
  }

  Stream<List<TransactionModel>> watchMyTransactionsAsBuyer(
    String buyerId, {
    int limit = 200,
  }) {
    final String b = buyerId.trim();
    if (b.isEmpty) {
      return Stream<List<TransactionModel>>.value(const <TransactionModel>[]);
    }
    try {
      return _transactions
          .where('buyerId', isEqualTo: b)
          .limit(limit)
          .snapshots()
          .map((snapshot) {
        final List<TransactionModel> out =
            snapshot.docs.map(TransactionModel.fromDocument).toList();
        out.sort((a, b) {
          final int ta = a.updatedAt?.millisecondsSinceEpoch ??
              a.createdAt?.millisecondsSinceEpoch ??
              0;
          final int tb = b.updatedAt?.millisecondsSinceEpoch ??
              b.createdAt?.millisecondsSinceEpoch ??
              0;
          return tb.compareTo(ta);
        });
        return out;
      });
    } catch (_) {
      return Stream<List<TransactionModel>>.value(const <TransactionModel>[]);
    }
  }

  Future<TransactionModel?> fetchMyTransactionForListing({
    required String listingId,
    required String userId,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final String l = listingId.trim();
    final String u = userId.trim();
    if (l.isEmpty || u.isEmpty) return null;
    try {
      final QuerySnapshot<Map<String, dynamic>> asBuyer = await _transactions
          .where('listingId', isEqualTo: l)
          .where('buyerId', isEqualTo: u)
          .limit(1)
          .get()
          .timeout(timeout);
      if (asBuyer.docs.isNotEmpty) {
        return TransactionModel.fromDocument(asBuyer.docs.first);
      }
      final QuerySnapshot<Map<String, dynamic>> asSeller = await _transactions
          .where('listingId', isEqualTo: l)
          .where('sellerId', isEqualTo: u)
          .limit(1)
          .get()
          .timeout(timeout);
      if (asSeller.docs.isNotEmpty) {
        return TransactionModel.fromDocument(asSeller.docs.first);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> createTransaction({
    required String listingId,
    required String buyerId,
    required String sellerId,
    required String offerId,
    required String conversationId,
    required double agreedAmount,
    String initialStatus = 'active',
  }) async {
    final String l = listingId.trim();
    final String b = buyerId.trim();
    final String s = sellerId.trim();
    final String o = offerId.trim();
    if (l.isEmpty || b.isEmpty || s.isEmpty || o.isEmpty) return null;
    if (agreedAmount <= 0) return null;
    final String st = initialStatus.trim().isEmpty ? 'active' : initialStatus.trim();

    final DocumentReference<Map<String, dynamic>> ref = _transactions.doc();
    await ref.set(<String, dynamic>{
      'listingId': l,
      'buyerId': b,
      'sellerId': s,
      'offerId': o,
      'conversationId': conversationId.trim(),
      'agreedAmount': agreedAmount,
      'status': st,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'completedAt': null,
    });
    return ref.id;
  }

  /// Creates a transaction record for a seller-marked manual sale.
  ///
  /// This keeps "history" consistent even when the seller does not accept an
  /// in-app offer. Use [fetchMyTransactionForListing] first to avoid duplicates.
  Future<String?> createManualSaleTransaction({
    required String listingId,
    required String sellerId,
    double agreedAmount = 0,
  }) async {
    final String l = listingId.trim();
    final String s = sellerId.trim();
    if (l.isEmpty || s.isEmpty) return null;
    final double amount = agreedAmount.isFinite && agreedAmount > 0
        ? agreedAmount
        : 0;

    final DocumentReference<Map<String, dynamic>> ref = _transactions.doc();
    await ref.set(<String, dynamic>{
      'listingId': l,
      'buyerId': manualPartyId,
      'sellerId': s,
      'offerId': manualPartyId,
      'conversationId': '',
      'agreedAmount': amount,
      'status': 'completed',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'completedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> markCompleted(String transactionId) async {
    if (transactionId.trim().isEmpty) return;
    await _txRef(transactionId).update(<String, dynamic>{
      'status': 'completed',
      'updatedAt': FieldValue.serverTimestamp(),
      'completedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<TransactionReviewModel>> watchReviews({
    required String transactionId,
    int limit = 20,
  }) {
    try {
      return _reviewsRef(transactionId)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs.map(TransactionReviewModel.fromDocument).toList();
      });
    } catch (_) {
      return Stream<List<TransactionReviewModel>>.value(
        const <TransactionReviewModel>[],
      );
    }
  }

  Future<bool> submitReview({
    required TransactionModel tx,
    required String authorId,
    required double score,
    required String text,
  }) async {
    final String a = authorId.trim();
    if (a.isEmpty) return false;
    if (score < 0 || score > 5) return false;
    if (tx.status != 'completed') return false;
    // Only transaction participants can review.
    if (a != tx.buyerId && a != tx.sellerId) {
      return false;
    }

    // Rate the counterparty (both users can rate each other).
    final String recipientId = (a == tx.buyerId) ? tx.sellerId : tx.buyerId;
    // Manual/off-app sales don't have a real counterparty to rate.
    if (recipientId.trim().isEmpty || recipientId == manualPartyId) return false;

    final DocumentReference<Map<String, dynamic>> reviewRef = _reviewsRef(tx.transactionId).doc(a);
    final DocumentSnapshot<Map<String, dynamic>> existing = await reviewRef.get();
    if (existing.exists) return false;

    await reviewRef.set(<String, dynamic>{
      'authorId': a,
      'sellerId': tx.sellerId,
      'buyerId': tx.buyerId,
      'score': score,
      'text': text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Update denormalized aggregates on recipient's user profile.
    await _authService.addSellerRating(sellerId: recipientId, score: score);
    return true;
  }
}

