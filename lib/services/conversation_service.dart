import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/conversation_model.dart';
import '../models/conversation_message_model.dart';

class ConversationService {
  ConversationService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('conversations');

  DocumentReference<Map<String, dynamic>> _conversationRef(String conversationId) =>
      _conversations.doc(conversationId);

  CollectionReference<Map<String, dynamic>> _messagesRef(String conversationId) =>
      _conversationRef(conversationId).collection('messages');

  Future<ConversationModel?> getOrCreateConversation({
    required String listingId,
    required String buyerId,
    required String sellerId,
  }) async {
    final String l = listingId.trim();
    final String b = buyerId.trim();
    final String s = sellerId.trim();
    if (l.isEmpty || b.isEmpty || s.isEmpty) return null;

    final QuerySnapshot<Map<String, dynamic>> existing = await _conversations
        .where('listingId', isEqualTo: l)
        .where('buyerId', isEqualTo: b)
        .where('sellerId', isEqualTo: s)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      return ConversationModel.fromDocument(existing.docs.first);
    }

    final DocumentReference<Map<String, dynamic>> ref = _conversations.doc();
    await ref.set(<String, dynamic>{
      'listingId': l,
      'buyerId': b,
      'sellerId': s,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessageAt': null,
      'lastMessagePreview': '',
    });
    final DocumentSnapshot<Map<String, dynamic>> doc = await ref.get();
    if (!doc.exists) return null;
    return ConversationModel.fromDocument(doc);
  }

  Stream<ConversationModel?> watchConversation(String conversationId) {
    try {
      return _conversationRef(conversationId).snapshots().map((doc) {
        if (!doc.exists) return null;
        return ConversationModel.fromDocument(doc);
      });
    } catch (_) {
      return Stream<ConversationModel?>.value(null);
    }
  }

  Stream<List<ConversationMessageModel>> watchMessages({
    required String conversationId,
    int limit = 200,
  }) {
    try {
      return _messagesRef(conversationId)
          .orderBy('createdAt', descending: false)
          .limit(limit)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs.map(ConversationMessageModel.fromDocument).toList();
      });
    } catch (_) {
      return Stream<List<ConversationMessageModel>>.value(
        const <ConversationMessageModel>[],
      );
    }
  }

  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String text,
  }) async {
    final String trimmed = text.trim();
    if (conversationId.trim().isEmpty) return;
    if (senderId.trim().isEmpty) return;
    if (trimmed.isEmpty) return;

    final DocumentReference<Map<String, dynamic>> convo = _conversationRef(
      conversationId,
    );
    final DocumentReference<Map<String, dynamic>> msg =
        _messagesRef(conversationId).doc();

    final String preview = _preview(trimmed);
    final Timestamp now = Timestamp.now();

    final WriteBatch batch = _firestore.batch();
    batch.set(msg, <String, dynamic>{
      'senderId': senderId,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
      'clientCreatedAtMs': now.millisecondsSinceEpoch,
    });
    batch.update(convo, <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessagePreview': preview,
    });
    await batch.commit();
  }
}

String _preview(String message) {
  final String cleaned = message.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (cleaned.length <= 140) return cleaned;
  return '${cleaned.substring(0, 140)}…';
}

