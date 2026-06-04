import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../constants/support_ticket_categories.dart';
import '../l10n/app_text.dart';
import '../models/support_ticket_model.dart';
import '../services/support_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/language_menu_button.dart';
import 'new_support_ticket_screen.dart';
import 'support_ticket_thread_screen.dart';

class SupportTicketsScreen extends StatelessWidget {
  const SupportTicketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final SupportService supportService = SupportService();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          AppText.t(context, 'ช่วยเหลือและสนับสนุน', 'Help & support'),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
      ),
      floatingActionButton: user == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final bool? submitted = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => const NewSupportTicketScreen(),
                  ),
                );
                if (submitted == true && context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: AppColors.white,
              icon: const Icon(Icons.add_comment_outlined),
              label: Text(AppText.t(context, 'ติดต่อใหม่', 'New request')),
            ),
      body: SafeArea(
        top: false,
        child: user == null
            ? Center(
                child: Text(
                  AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.'),
                ),
              )
            : StreamBuilder<List<SupportTicketModel>>(
                stream: supportService.watchMyTickets(userId: user.uid),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final List<SupportTicketModel> tickets =
                      snapshot.data ?? const <SupportTicketModel>[];
                  if (tickets.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          AppText.t(
                            context,
                            'ยังไม่มีคำขอสนับสนุน\nแตะปุ่มด้านล่างเพื่อติดต่อทีมงาน',
                            'No support requests yet.\nTap the button to contact us.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            height: 1.4,
                          ),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                    itemCount: tickets.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final SupportTicketModel t = tickets[index];
                      return _TicketTile(ticket: t);
                    },
                  );
                },
              ),
      ),
    );
  }
}

class _TicketTile extends StatelessWidget {
  const _TicketTile({required this.ticket});

  final SupportTicketModel ticket;

  String _statusLabel(BuildContext context) {
    switch (ticket.status) {
      case 'replied':
        return AppText.t(context, 'มีการตอบกลับ', 'Replied');
      case 'closed':
        return AppText.t(context, 'ปิดแล้ว', 'Closed');
      case 'open':
      default:
        return AppText.t(context, 'รอดำเนินการ', 'Open');
    }
  }

  Color _statusColor() {
    switch (ticket.status) {
      case 'replied':
        return AppColors.primaryGreen;
      case 'closed':
        return Colors.grey.shade700;
      case 'open':
      default:
        return Colors.orange.shade800;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String locale = AppText.isThai(context) ? 'th' : 'en';
    final DateTime? updated = ticket.updatedAt ?? ticket.createdAt;
    final String when = updated != null
        ? DateFormat('d MMM yyyy, HH:mm', locale).format(updated)
        : '-';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) =>
                  SupportTicketThreadScreen(ticketId: ticket.ticketId),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      ticket.subject,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _statusColor().withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _statusLabel(context),
                      style: TextStyle(
                        color: _statusColor(),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                supportTicketCategoryLabel(context, ticket.category),
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 4),
              Text(
                when,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              if (ticket.lastMessagePreview.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  ticket.lastMessagePreview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.3),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
