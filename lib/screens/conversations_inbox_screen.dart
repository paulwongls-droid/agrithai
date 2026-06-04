import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../models/conversation_model.dart';
import '../services/conversation_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/async_buyer_summary.dart';
import '../widgets/async_listing_title.dart';
import '../widgets/language_menu_button.dart';
import 'conversation_thread_screen.dart';

/// Lists Firestore [ConversationModel] threads for the signed-in user (buyer or seller).
class ConversationsInboxScreen extends StatelessWidget {
  const ConversationsInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final ConversationService conversationService = ConversationService();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(AppText.t(context, 'แชท', 'Chats')),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: user == null
            ? Center(
                child: Text(
                  AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.'),
                ),
              )
            : StreamBuilder<List<ConversationModel>>(
                stream: conversationService.watchMyConversations(
                  userId: user.uid,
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
                            'Could not load chats or access was denied.',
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
                  final List<ConversationModel> rows =
                      snap.data ?? const <ConversationModel>[];
                  if (rows.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          AppText.t(
                            context,
                            'ยังไม่มีการสนทนา\nเปิดแชทจากหน้ารายละเอียดประกาศ',
                            'No conversations yet.\nOpen chat from a listing.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: rows.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final ConversationModel c = rows[i];
                      final bool iAmSeller =
                          user.uid.trim() == c.sellerId.trim();
                      final String counterpartyId = iAmSeller
                          ? c.buyerId.trim()
                          : c.sellerId.trim();
                      return Card(
                        elevation: 0.8,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ConversationThreadScreen(
                                  conversationId: c.conversationId,
                                  title: AppText.t(context, 'แชท', 'Chat'),
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                AsyncListingTitle(
                                  listingId: c.listingId,
                                  maxLines: 2,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                AsyncBuyerSummary(
                                  buyerId: counterpartyId,
                                  roleLabelThai: iAmSeller
                                      ? 'ผู้ซื้อ'
                                      : 'ผู้ขาย',
                                  roleLabelEnglish: iAmSeller
                                      ? 'Buyer'
                                      : 'Seller',
                                ),
                                if (c
                                    .lastMessagePreview
                                    .isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 8),
                                  Text(
                                    c.lastMessagePreview,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.25,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}
