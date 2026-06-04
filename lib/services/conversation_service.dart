import 'dart:async';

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

  /// Live list of conversations where [userId] is buyer or seller, newest first.
  Stream<List<ConversationModel>> watchMyConversations({
    required String userId,
    int limitPerRole = 100,
  }) {
    final String u = userId.trim();
    if (u.isEmpty) {
      return Stream<List<ConversationModel>>.value(
        const <ConversationModel>[],
      );
    }

    final Stream<QuerySnapshot<Map<String, dynamic>>> buyerSnapshots =
        _conversations
            .where('buyerId', isEqualTo: u)
            .orderBy('updatedAt', descending: true)
            .limit(limitPerRole)
            .snapshots();

    final Stream<QuerySnapshot<Map<String, dynamic>>> sellerSnapshots =
        _conversations
            .where('sellerId', isEqualTo: u)
            .orderBy('updatedAt', descending: true)
            .limit(limitPerRole)
            .snapshots();

    return Stream<List<ConversationModel>>.multi((controller) {
      QuerySnapshot<Map<String, dynamic>>? buyerSnap;
      QuerySnapshot<Map<String, dynamic>>? sellerSnap;

      void emitMerged() {
        if (buyerSnap == null || sellerSnap == null) return;
        final Map<String, ConversationModel> byId =
            <String, ConversationModel>{};
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in buyerSnap!.docs) {
          byId[doc.id] = ConversationModel.fromDocument(doc);
        }
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in sellerSnap!.docs) {
          byId[doc.id] = ConversationModel.fromDocument(doc);
        }
        final List<ConversationModel> merged = byId.values.toList();
        merged.sort(_compareConversationsNewestFirst);
        controller.add(merged);
      }

      late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> subB;
      late final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> subS;
      subB = buyerSnapshots.listen(
        (QuerySnapshot<Map<String, dynamic>> s) {
          buyerSnap = s;
          emitMerged();
        },
        onError: controller.addError,
      );
      subS = sellerSnapshots.listen(
        (QuerySnapshot<Map<String, dynamic>> s) {
          sellerSnap = s;
          emitMerged();
        },
        onError: controller.addError,
      );

      controller.onCancel = () async {
        await subB.cancel();
        await subS.cancel();
      };
    });
  }
}

int _compareConversationsNewestFirst(ConversationModel a, ConversationModel b) {
  final DateTime? ta = a.lastMessageAt ?? a.updatedAt ?? a.createdAt;
  final DateTime? tb = b.lastMessageAt ?? b.updatedAt ?? b.createdAt;
  if (ta == null && tb == null) return 0;
  if (ta == null) return 1;
  if (tb == null) return -1;
  return tb.compareTo(ta);
}

String _preview(String message) {
  final String cleaned = message.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (cleaned.length <= 140) return cleaned;
  return '${cleaned.substring(0, 140)}…';
}

