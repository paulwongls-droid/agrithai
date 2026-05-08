import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionReviewModel {
  final String reviewId; // uid of author
  final String authorId;
  final String sellerId;
  final String buyerId;
  final double score;
  final String text;
  final DateTime? createdAt;

  const TransactionReviewModel({
    required this.reviewId,
    required this.authorId,
    required this.sellerId,
    required this.buyerId,
    required this.score,
    required this.text,
    required this.createdAt,
  });

  factory TransactionReviewModel.fromMap(
    Map<String, dynamic> map, {
    required String reviewId,
  }) {
    return TransactionReviewModel(
      reviewId: reviewId,
      authorId: (map['authorId'] as String?) ?? '',
      sellerId: (map['sellerId'] as String?) ?? '',
      buyerId: (map['buyerId'] as String?) ?? '',
      score: (map['score'] as num?)?.toDouble() ?? 0.0,
      text: (map['text'] as String?) ?? '',
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  factory TransactionReviewModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TransactionReviewModel.fromMap(
      doc.data() ?? <String, dynamic>{},
      reviewId: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'authorId': authorId,
      'sellerId': sellerId,
      'buyerId': buyerId,
      'score': score,
      'text': text,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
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

