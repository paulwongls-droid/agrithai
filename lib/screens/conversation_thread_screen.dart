import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../models/conversation_message_model.dart';
import '../models/conversation_model.dart';
import '../services/conversation_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/async_buyer_summary.dart';
import '../widgets/async_listing_title.dart';
import '../widgets/language_menu_button.dart';

class ConversationThreadScreen extends StatefulWidget {
  const ConversationThreadScreen({
    super.key,
    required this.conversationId,
    this.title,
  });

  final String conversationId;
  final String? title;

  @override
  State<ConversationThreadScreen> createState() =>
      _ConversationThreadScreenState();
}

class _ConversationThreadScreenState extends State<ConversationThreadScreen> {
  final ConversationService _conversationService = ConversationService();
  final TextEditingController _composer = TextEditingController();
  bool _sending = false;

  /// Label above bubbles sent by the signed-in user: `Name (You)` / `ชื่อ (คุณ)`.
  String _mineSenderLabel(BuildContext context, String profileDisplayName) {
    final String you = AppText.t(context, 'คุณ', 'You');
    final String trimmed = profileDisplayName.trim();
    if (trimmed.isEmpty) return you;
    return '$trimmed ($you)';
  }

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _snack(AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.'));
      return;
    }
    final String text = _composer.text.trim();
    if (text.isEmpty) return;
    if (text.length > 1500) {
      _snack(AppText.t(context, 'ข้อความยาวเกินไป', 'Message is too long.'));
      return;
    }
    setState(() => _sending = true);
    try {
      await _conversationService.sendMessage(
        conversationId: widget.conversationId,
        senderId: user.uid,
        text: text,
      );
      if (mounted) _composer.clear();
    } catch (e) {
      if (mounted) {
        _snack(AppText.t(context, 'ส่งไม่สำเร็จ', 'Could not send.'));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _appBarTitle({
    required ConversationModel? conv,
    required String fallbackTitle,
  }) {
    if (conv == null || conv.listingId.trim().isEmpty) {
      return BrandedAppBarTitle(fallbackTitle);
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('listings')
          .doc(conv.listingId.trim())
          .snapshots(),
      builder: (context, listingSnap) {
        final Map<String, dynamic>? m = listingSnap.data?.data();
        final String listingTitle = (m?['title'] as String?)?.trim() ?? '';
        final String barTitle = listingTitle.isNotEmpty
            ? listingTitle
            : fallbackTitle;
        return BrandedAppBarTitle(barTitle);
      },
    );
  }

  Widget _conversationBody({
    required BuildContext context,
    required User user,
    required String locale,
    required AsyncSnapshot<ConversationModel?> convSnap,
    required ConversationModel? conv,
  }) {
    if (convSnap.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppText.t(
              context,
              'โหลดแชทไม่สำเร็จหรือไม่มีสิทธิ์',
              'Could not load chat or access was denied.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (convSnap.connectionState == ConnectionState.waiting && conv == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (conv == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppText.t(context, 'ไม่พบการสนทนา', 'Conversation not found.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final bool iAmSeller = user.uid.trim() == conv.sellerId.trim();
    final String counterpartyId = iAmSeller
        ? conv.buyerId.trim()
        : conv.sellerId.trim();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, profileSnap) {
        final Map<String, dynamic>? profileData = profileSnap.data?.data();
        final String fromDoc =
            (profileData?['displayName'] as String?)?.trim() ?? '';
        final String myDisplayName = fromDoc.isNotEmpty
            ? fromDoc
            : (user.displayName ?? '').trim();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Card(
                elevation: 0.8,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      AsyncListingTitle(
                        listingId: conv.listingId,
                        maxLines: 2,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AsyncBuyerSummary(
                        buyerId: counterpartyId,
                        roleLabelThai: iAmSeller ? 'ผู้ซื้อ' : 'ผู้ขาย',
                        roleLabelEnglish: iAmSeller ? 'Buyer' : 'Seller',
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<ConversationMessageModel>>(
                stream: _conversationService.watchMessages(
                  conversationId: widget.conversationId,
                ),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          AppText.t(
                            context,
                            'โหลดแชทไม่สำเร็จหรือไม่มีสิทธิ์',
                            'Could not load chat or access was denied.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final List<ConversationMessageModel> msgs =
                      snap.data ?? const <ConversationMessageModel>[];
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    itemCount: msgs.length,
                    itemBuilder: (context, i) {
                      final ConversationMessageModel m = msgs[i];
                      final bool mine = m.senderId == user.uid;
                      final DateTime? at = m.createdAt;
                      final String time = at != null
                          ? DateFormat('d MMM HH:mm', locale).format(at)
                          : '';
                      return Align(
                        alignment: mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.82,
                          ),
                          decoration: BoxDecoration(
                            color: mine
                                ? AppColors.primaryTint12
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                mine
                                    ? _mineSenderLabel(context, myDisplayName)
                                    : AppText.t(context, 'อีกฝ่าย', 'Other'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                m.text,
                                style: const TextStyle(height: 1.35),
                              ),
                              if (time.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 6),
                                Text(
                                  time,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Material(
                elevation: 8,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _composer,
                          minLines: 1,
                          maxLines: 5,
                          maxLength: 1500,
                          decoration: InputDecoration(
                            hintText: AppText.t(
                              context,
                              'พิมพ์ข้อความ…',
                              'Type a message…',
                            ),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _sending ? null : _send,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.all(14),
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: AppColors.white,
                        ),
                        child: _sending
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String locale = AppText.isThai(context) ? 'th' : 'en';
    final String fallbackTitle =
        widget.title ?? AppText.t(context, 'แชท', 'Chat');

    return StreamBuilder<ConversationModel?>(
      stream: _conversationService.watchConversation(widget.conversationId),
      builder: (context, convSnap) {
        final ConversationModel? conv = convSnap.data;

        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: AppColors.white,
            title: _appBarTitle(conv: conv, fallbackTitle: fallbackTitle),
            actions: const <Widget>[
              Padding(
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: LanguageMenuButton(iconColor: AppColors.white),
              ),
            ],
          ),
          body: user == null
              ? Center(
                  child: Text(
                    AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.'),
                  ),
                )
              : _conversationBody(
                  context: context,
                  user: user,
                  locale: locale,
                  convSnap: convSnap,
                  conv: conv,
                ),
        );
      },
    );
  }
}
