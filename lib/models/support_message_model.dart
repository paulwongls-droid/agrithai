import 'package:cloud_firestore/cloud_firestore.dart';

class SupportMessageModel {
  final String messageId;
  final String senderId;
  final String senderRole; // user | admin (optional)
  final String text;
  final DateTime? createdAt;

  const SupportMessageModel({
    required this.messageId,
    required this.senderId,
    this.senderRole = 'user',
    required this.text,
    required this.createdAt,
  });

  factory SupportMessageModel.fromMap(
    Map<String, dynamic> map, {
    required String messageId,
  }) {
    return SupportMessageModel(
      messageId: messageId,
      senderId: (map['senderId'] as String?) ?? '',
      senderRole: (map['senderRole'] as String?) ?? 'user',
      text: (map['text'] as String?) ?? '',
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  factory SupportMessageModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return SupportMessageModel.fromMap(
      doc.data() ?? <String, dynamic>{},
      messageId: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'senderId': senderId,
      'senderRole': senderRole,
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

