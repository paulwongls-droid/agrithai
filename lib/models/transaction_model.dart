import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionModel {
  final String transactionId;
  final String listingId;
  final String buyerId;
  final String sellerId;
  final String offerId;
  final String conversationId;
  final double agreedAmount;
  final String status; // active | completed
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;

  const TransactionModel({
    required this.transactionId,
    required this.listingId,
    required this.buyerId,
    required this.sellerId,
    required this.offerId,
    required this.conversationId,
    required this.agreedAmount,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.completedAt,
  });

  factory TransactionModel.fromMap(
    Map<String, dynamic> map, {
    required String transactionId,
  }) {
    return TransactionModel(
      transactionId: transactionId,
      listingId: (map['listingId'] as String?) ?? '',
      buyerId: (map['buyerId'] as String?) ?? '',
      sellerId: (map['sellerId'] as String?) ?? '',
      offerId: (map['offerId'] as String?) ?? '',
      conversationId: (map['conversationId'] as String?) ?? '',
      agreedAmount: (map['agreedAmount'] as num?)?.toDouble() ?? 0.0,
      status: (map['status'] as String?) ?? 'active',
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
      completedAt: _parseDateTime(map['completedAt']),
    );
  }

  factory TransactionModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TransactionModel.fromMap(
      doc.data() ?? <String, dynamic>{},
      transactionId: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'listingId': listingId,
      'buyerId': buyerId,
      'sellerId': sellerId,
      'offerId': offerId,
      'conversationId': conversationId,
      'agreedAmount': agreedAmount,
      'status': status,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
    };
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

