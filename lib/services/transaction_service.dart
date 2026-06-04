import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/transaction_model.dart';
import '../models/transaction_review_model.dart';

/// Outcome of [TransactionService.submitReview] for UI copy and logging.
enum SubmitReviewResult {
  success,
  emptyAuthor,
  invalidScore,
  transactionNotCompleted,
  notParticipant,
  noCounterpartyToRate,
  alreadyReviewed,
  reviewSaveFailed,
  /// Review document exists but Cloud Function sync did not complete (deploy/network).
  ratingAggregationFailed,
}

class TransactionService {
  TransactionService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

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

  Future<SubmitReviewResult> submitReview({
    required TransactionModel tx,
    required String authorId,
    required double score,
    required String text,
  }) async {
    final String a = authorId.trim();
    if (a.isEmpty) {
      developer.log('submitReview: empty author', name: 'TransactionService');
      return SubmitReviewResult.emptyAuthor;
    }
    if (score < 0 || score > 5) {
      developer.log('submitReview: invalid score=$score', name: 'TransactionService');
      return SubmitReviewResult.invalidScore;
    }
    if (tx.status != 'completed') {
      developer.log(
        'submitReview: tx not completed status=${tx.status} id=${tx.transactionId}',
        name: 'TransactionService',
      );
      return SubmitReviewResult.transactionNotCompleted;
    }
    // Only transaction participants can review.
    if (a != tx.buyerId && a != tx.sellerId) {
      developer.log(
        'submitReview: author not participant tx=${tx.transactionId}',
        name: 'TransactionService',
      );
      return SubmitReviewResult.notParticipant;
    }

    // Rate the counterparty (both users can rate each other).
    final String recipientId = (a == tx.buyerId) ? tx.sellerId : tx.buyerId;
    // Manual/off-app sales don't have a real counterparty to rate.
    if (recipientId.trim().isEmpty || recipientId == manualPartyId) {
      developer.log(
        'submitReview: no counterparty recipient=$recipientId',
        name: 'TransactionService',
      );
      return SubmitReviewResult.noCounterpartyToRate;
    }

    final DocumentReference<Map<String, dynamic>> reviewRef =
        _reviewsRef(tx.transactionId).doc(a);
    final DocumentSnapshot<Map<String, dynamic>> existing;
    try {
      existing = await reviewRef.get();
    } catch (e, st) {
      developer.log(
        'submitReview: load existing review failed tx=${tx.transactionId}',
        name: 'TransactionService',
        error: e,
        stackTrace: st,
      );
      return SubmitReviewResult.reviewSaveFailed;
    }
    if (existing.exists) {
      developer.log(
        'submitReview: already reviewed tx=${tx.transactionId} author=$a',
        name: 'TransactionService',
      );
      return SubmitReviewResult.alreadyReviewed;
    }

    try {
      await reviewRef.set(<String, dynamic>{
        'authorId': a,
        'sellerId': tx.sellerId,
        'buyerId': tx.buyerId,
        'score': score,
        'text': text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e, st) {
      developer.log(
        'submitReview: reviewSaveFailed tx=${tx.transactionId}',
        name: 'TransactionService',
        error: e,
        stackTrace: st,
      );
      return SubmitReviewResult.reviewSaveFailed;
    }

    // HTTPS callable (Gen2): Firestore triggers are not used — DB region
    // (e.g. asia-southeast3) may be unsupported for Eventarc + Gen2 triggers.
    try {
      final HttpsCallable callable = FirebaseFunctions.instanceFor(
        region: 'asia-southeast1',
      ).httpsCallable('syncTransactionReviewRating');
      await callable.call(<String, dynamic>{'transactionId': tx.transactionId});
    } on FirebaseFunctionsException catch (e, st) {
      developer.log(
        'submitReview: rating sync callable failed code=${e.code} '
        'message=${e.message}',
        name: 'TransactionService',
        error: e,
        stackTrace: st,
      );
      return SubmitReviewResult.ratingAggregationFailed;
    } catch (e, st) {
      developer.log(
        'submitReview: rating sync failed $e',
        name: 'TransactionService',
        error: e,
        stackTrace: st,
      );
      return SubmitReviewResult.ratingAggregationFailed;
    }

    developer.log(
      'submitReview: success tx=${tx.transactionId} author=$a '
      'recipient=$recipientId stars=$score',
      name: 'TransactionService',
    );
    return SubmitReviewResult.success;
  }
}

