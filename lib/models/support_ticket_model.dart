import 'package:cloud_firestore/cloud_firestore.dart';

class SupportTicketModel {
  final String ticketId;
  final String createdBy;
  final String category;
  final String subject;
  final String status; // open | replied | closed
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastMessageAt;
  final String lastMessagePreview;
  final String listingId;
  final String offerId;
  final String transactionId;

  const SupportTicketModel({
    required this.ticketId,
    required this.createdBy,
    required this.category,
    required this.subject,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.lastMessageAt,
    required this.lastMessagePreview,
    this.listingId = '',
    this.offerId = '',
    this.transactionId = '',
  });

  factory SupportTicketModel.fromMap(
    Map<String, dynamic> map, {
    required String ticketId,
  }) {
    final Map<String, dynamic> ctx =
        (map['context'] as Map?)?.cast<String, dynamic>() ??
            const <String, dynamic>{};
    return SupportTicketModel(
      ticketId: ticketId,
      createdBy: (map['createdBy'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'other',
      subject: (map['subject'] as String?) ?? '',
      status: (map['status'] as String?) ?? 'open',
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
      lastMessageAt: _parseDateTime(map['lastMessageAt']),
      lastMessagePreview: (map['lastMessagePreview'] as String?) ?? '',
      listingId: (ctx['listingId'] as String?) ?? '',
      offerId: (ctx['offerId'] as String?) ?? '',
      transactionId: (ctx['transactionId'] as String?) ?? '',
    );
  }

  factory SupportTicketModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return SupportTicketModel.fromMap(doc.data() ?? <String, dynamic>{}, ticketId: doc.id);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'createdBy': createdBy,
      'category': category,
      'subject': subject,
      'status': status,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'lastMessageAt': lastMessageAt != null ? Timestamp.fromDate(lastMessageAt!) : null,
      'lastMessagePreview': lastMessagePreview,
      'context': <String, dynamic>{
        if (listingId.trim().isNotEmpty) 'listingId': listingId.trim(),
        if (offerId.trim().isNotEmpty) 'offerId': offerId.trim(),
        if (transactionId.trim().isNotEmpty)
          'transactionId': transactionId.trim(),
      },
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

