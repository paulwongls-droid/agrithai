import 'package:cloud_firestore/cloud_firestore.dart';

class ConversationMessageModel {
  final String messageId;
  final String senderId;
  final String text;
  final DateTime? createdAt;

  const ConversationMessageModel({
    required this.messageId,
    required this.senderId,
    required this.text,
    required this.createdAt,
  });

  factory ConversationMessageModel.fromMap(
    Map<String, dynamic> map, {
    required String messageId,
  }) {
    return ConversationMessageModel(
      messageId: messageId,
      senderId: (map['senderId'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  factory ConversationMessageModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ConversationMessageModel.fromMap(
      doc.data() ?? <String, dynamic>{},
      messageId: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'senderId': senderId,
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

