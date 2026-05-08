import 'package:cloud_firestore/cloud_firestore.dart';

class OfferModel {
  /// Offer documents expire after this many days if still pending.
  static const int activePendingDays = 7;

  final String offerId;
  final String listingId;
  final String buyerId;
  final String sellerId;
  final double amount;
  final String status; // pending | accepted | declined | cancelled | expired
  final DateTime? createdAt;
  final DateTime? respondedAt;
  /// Client-written deadline; after this (while still pending) the offer is treated as expired.
  final DateTime? expiresAt;
  final String conversationId;
  final String transactionId;

  const OfferModel({
    required this.offerId,
    required this.listingId,
    required this.buyerId,
    required this.sellerId,
    required this.amount,
    required this.status,
    required this.createdAt,
    required this.respondedAt,
    this.expiresAt,
    required this.conversationId,
    required this.transactionId,
  });

  /// Pending and the deadline has passed (by [expiresAt] or [createdAt] + [activePendingDays]).
  ///
  /// If timestamps are missing, pending offers are treated as stale so farmers can renew after bad writes or migrations.
  bool get isStalePending {
    if (status != 'pending') return false;
    final DateTime? deadline = expiresAt ?? createdAt?.add(
      const Duration(days: activePendingDays),
    );
    if (deadline == null) return true;
    return !DateTime.now().isBefore(deadline);
  }

  /// Shown as expired in UI (stored `expired` or time-elapsed pending).
  bool get displayAsExpired => status == 'expired' || isStalePending;

  /// Buyer cannot submit another offer while this is true (unless listing allows retry after terminal state).
  bool get blocksBuyerNewOffer {
    if (status == 'accepted') return true;
    if (status == 'pending' && !isStalePending) return true;
    return false;
  }

  /// Seller may still accept or decline (pending and within the active window).
  bool get sellerCanRespond => status == 'pending' && !isStalePending;

  factory OfferModel.fromMap(
    Map<String, dynamic> map, {
    required String offerId,
    required String listingId,
  }) {
    return OfferModel(
      offerId: offerId,
      listingId: listingId,
      buyerId: (map['buyerId'] as String?) ?? '',
      sellerId: (map['sellerId'] as String?) ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      status: (map['status'] as String?) ?? 'pending',
      createdAt: _parseDateTime(map['createdAt']),
      respondedAt: _parseDateTime(map['respondedAt']),
      expiresAt: _parseDateTime(map['expiresAt']),
      conversationId: (map['conversationId'] as String?) ?? '',
      transactionId: (map['transactionId'] as String?) ?? '',
    );
  }

  factory OfferModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    required String listingId,
  }) {
    return OfferModel.fromMap(
      doc.data() ?? <String, dynamic>{},
      offerId: doc.id,
      listingId: listingId,
    );
  }

  factory OfferModel.fromCollectionGroupDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final String listingId = doc.reference.parent.parent?.id ?? '';
    return OfferModel.fromMap(
      doc.data(),
      offerId: doc.id,
      listingId: listingId,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'buyerId': buyerId,
      'sellerId': sellerId,
      'amount': amount,
      'status': status,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'respondedAt': respondedAt != null ? Timestamp.fromDate(respondedAt!) : null,
      if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt!),
      if (conversationId.trim().isNotEmpty) 'conversationId': conversationId.trim(),
      if (transactionId.trim().isNotEmpty) 'transactionId': transactionId.trim(),
    };
  }

  /// Latest offer per listing + buyer (for cross-listing seller inboxes).
  static List<OfferModel> dedupeLatestPerListingAndBuyer(
    Iterable<OfferModel> offers,
  ) {
    final Map<String, OfferModel> best = <String, OfferModel>{};
    for (final OfferModel o in offers) {
      if (o.listingId.isEmpty || o.buyerId.isEmpty) continue;
      final String k = '${o.listingId}|${o.buyerId}';
      final OfferModel? prev = best[k];
      if (prev == null) {
        best[k] = o;
        continue;
      }
      final int ta = o.createdAt?.millisecondsSinceEpoch ?? 0;
      final int tb = prev.createdAt?.millisecondsSinceEpoch ?? 0;
      if (ta >= tb) {
        best[k] = o;
      }
    }
    final List<OfferModel> list = best.values.toList();
    list.sort((OfferModel a, OfferModel b) {
      final int ta = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final int tb = b.createdAt?.millisecondsSinceEpoch ?? 0;
      return tb.compareTo(ta);
    });
    return list;
  }

  /// Sort newest-first for client-side ordering. Missing [createdAt] sorts as oldest
  /// (0) unless tied, then [offerId] breaks ties so order is stable.
  static int compareNewestFirst(OfferModel a, OfferModel b) {
    final int ta = a.createdAt?.millisecondsSinceEpoch ?? 0;
    final int tb = b.createdAt?.millisecondsSinceEpoch ?? 0;
    final int c = tb.compareTo(ta);
    if (c != 0) return c;
    return b.offerId.compareTo(a.offerId);
  }

  /// One row per buyer for seller lists (latest activity wins).
  static List<OfferModel> dedupeByBuyer(Iterable<OfferModel> offers) {
    final Map<String, OfferModel> best = <String, OfferModel>{};
    for (final OfferModel o in offers) {
      if (o.buyerId.isEmpty) continue;
      final OfferModel? prev = best[o.buyerId];
      if (prev == null) {
        best[o.buyerId] = o;
        continue;
      }
      final int ta = o.createdAt?.millisecondsSinceEpoch ?? 0;
      final int tb = prev.createdAt?.millisecondsSinceEpoch ?? 0;
      if (ta >= tb) {
        best[o.buyerId] = o;
      }
    }
    final List<OfferModel> list = best.values.toList();
    list.sort((OfferModel a, OfferModel b) {
      final int ta = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final int tb = b.createdAt?.millisecondsSinceEpoch ?? 0;
      return tb.compareTo(ta);
    });
    return list;
  }
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}

