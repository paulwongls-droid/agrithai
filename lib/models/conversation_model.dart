import 'package:cloud_firestore/cloud_firestore.dart';

class ConversationModel {
  final String conversationId;
  final String listingId;
  final String buyerId;
  final String sellerId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastMessageAt;
  final String lastMessagePreview;

  const ConversationModel({
    required this.conversationId,
    required this.listingId,
    required this.buyerId,
    required this.sellerId,
    required this.createdAt,
    required this.updatedAt,
    required this.lastMessageAt,
    required this.lastMessagePreview,
  });

  factory ConversationModel.fromMap(
    Map<String, dynamic> map, {
    required String conversationId,
  }) {
    return ConversationModel(
      conversationId: conversationId,
      listingId: (map['listingId'] as String?) ?? '',
      buyerId: (map['buyerId'] as String?) ?? '',
      sellerId: (map['sellerId'] as String?) ?? '',
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
      lastMessageAt: _parseDateTime(map['lastMessageAt']),
      lastMessagePreview: (map['lastMessagePreview'] as String?) ?? '',
    );
  }

  factory ConversationModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ConversationModel.fromMap(
      doc.data() ?? <String, dynamic>{},
      conversationId: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'listingId': listingId,
      'buyerId': buyerId,
      'sellerId': sellerId,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'lastMessageAt': lastMessageAt != null ? Timestamp.fromDate(lastMessageAt!) : null,
      'lastMessagePreview': lastMessagePreview,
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

