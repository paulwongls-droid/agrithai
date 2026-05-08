import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/support_message_model.dart';
import '../models/support_ticket_model.dart';

class SupportService {
  SupportService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _tickets =>
      _firestore.collection('supportTickets');

  DocumentReference<Map<String, dynamic>> _ticketRef(String ticketId) =>
      _tickets.doc(ticketId);

  CollectionReference<Map<String, dynamic>> _messagesRef(String ticketId) =>
      _ticketRef(ticketId).collection('messages');

  Stream<List<SupportTicketModel>> watchMyTickets({
    required String userId,
    int limit = 50,
  }) {
    return _tickets
        .where('createdBy', isEqualTo: userId)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs.map(SupportTicketModel.fromDocument).toList();
        });
  }

  Stream<List<SupportTicketModel>> watchAllTickets({
    int limit = 80,
  }) {
    return _tickets
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs.map(SupportTicketModel.fromDocument).toList();
        });
  }

  Stream<List<SupportTicketModel>> watchTicketsByStatus({
    required String status,
    int limit = 80,
  }) {
    return _tickets
        .where('status', isEqualTo: status)
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs.map(SupportTicketModel.fromDocument).toList();
        });
  }

  Stream<SupportTicketModel?> watchTicket(String ticketId) {
    return _ticketRef(ticketId).snapshots().map((DocumentSnapshot<Map<String, dynamic>> doc) {
      if (!doc.exists) return null;
      return SupportTicketModel.fromDocument(doc);
    });
  }

  Stream<List<SupportMessageModel>> watchMessages({
    required String ticketId,
    int limit = 200,
  }) {
    return _messagesRef(ticketId)
        .orderBy('createdAt', descending: false)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs.map(SupportMessageModel.fromDocument).toList();
        });
  }

  Future<String?> createTicket({
    required String createdBy,
    required String category,
    required String subject,
    required String firstMessage,
    String listingId = '',
    String offerId = '',
    String transactionId = '',
  }) async {
    final String trimmedSubject = subject.trim();
    final String trimmedMessage = firstMessage.trim();
    if (createdBy.trim().isEmpty) return null;
    if (trimmedSubject.isEmpty) return null;
    if (trimmedMessage.isEmpty) return null;

    final DocumentReference<Map<String, dynamic>> ref = _tickets.doc();
    final String ticketId = ref.id;
    final DocumentReference<Map<String, dynamic>> msgRef =
        ref.collection('messages').doc();

    final String preview = _preview(trimmedMessage);
    final Timestamp now = Timestamp.now();

    // Write ticket first, then the first message, so security rules can read
    // the parent ticket when validating the message create.
    await ref.set(<String, dynamic>{
      'createdBy': createdBy,
      'category': category.trim().isEmpty ? 'other' : category.trim(),
      'subject': trimmedSubject,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessagePreview': preview,
      'context': <String, dynamic>{
        if (listingId.trim().isNotEmpty) 'listingId': listingId.trim(),
        if (offerId.trim().isNotEmpty) 'offerId': offerId.trim(),
        if (transactionId.trim().isNotEmpty)
          'transactionId': transactionId.trim(),
      },
      'clientCreatedAtMs': now.millisecondsSinceEpoch,
    });
    try {
      await msgRef.set(<String, dynamic>{
        'senderId': createdBy,
        'senderRole': 'user',
        'text': trimmedMessage,
        'createdAt': FieldValue.serverTimestamp(),
        'clientCreatedAtMs': now.millisecondsSinceEpoch,
      });
    } catch (_) {
      await ref.delete();
      return null;
    }
    return ticketId;
  }

  Future<void> sendMessage({
    required String ticketId,
    required String senderId,
    required String senderRole, // user | admin
    required String text,
  }) async {
    final String trimmed = text.trim();
    if (ticketId.trim().isEmpty) return;
    if (senderId.trim().isEmpty) return;
    if (trimmed.isEmpty) return;

    final DocumentReference<Map<String, dynamic>> ticket = _ticketRef(ticketId);
    final DocumentReference<Map<String, dynamic>> msg =
        _messagesRef(ticketId).doc();

    final String preview = _preview(trimmed);
    final Timestamp now = Timestamp.now();

    final WriteBatch batch = _firestore.batch();
    batch.set(msg, <String, dynamic>{
      'senderId': senderId,
      'senderRole': senderRole.trim().isEmpty ? 'user' : senderRole.trim(),
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
      'clientCreatedAtMs': now.millisecondsSinceEpoch,
    });
    batch.update(ticket, <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessagePreview': preview,
      'status': senderRole == 'admin' ? 'replied' : 'open',
    });
    await batch.commit();
  }

  Future<void> closeTicket({
    required String ticketId,
  }) async {
    if (ticketId.trim().isEmpty) return;
    await _ticketRef(ticketId).update(<String, dynamic>{
      'status': 'closed',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

String _preview(String message) {
  final String cleaned = message.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (cleaned.length <= 140) return cleaned;
  return '${cleaned.substring(0, 140)}…';
}

