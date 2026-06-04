import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../constants/support_ticket_categories.dart';
import '../l10n/app_text.dart';
import '../models/support_ticket_model.dart';
import '../services/admin_claim_service.dart';
import '../services/support_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/language_menu_button.dart';
import 'support_ticket_thread_screen.dart';

class AdminSupportInboxScreen extends StatefulWidget {
  const AdminSupportInboxScreen({super.key});

  @override
  State<AdminSupportInboxScreen> createState() =>
      _AdminSupportInboxScreenState();
}

class _AdminSupportInboxScreenState extends State<AdminSupportInboxScreen> {
  final SupportService _supportService = SupportService();
  final AdminClaimService _adminClaimService = AdminClaimService();
  bool _checking = true;
  bool _allowed = false;
  _InboxFilter _filter = _InboxFilter.open;

  Stream<List<SupportTicketModel>> _streamForFilter() {
    switch (_filter) {
      case _InboxFilter.open:
        return _supportService.watchTicketsByStatus(status: 'open');
      case _InboxFilter.replied:
        return _supportService.watchTicketsByStatus(status: 'replied');
      case _InboxFilter.closed:
        return _supportService.watchTicketsByStatus(status: 'closed');
      case _InboxFilter.all:
        return _supportService.watchAllTickets();
    }
  }

  @override
  void initState() {
    super.initState();
    _gate();
  }

  Future<void> _gate() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _checking = false;
          _allowed = false;
        });
      }
      return;
    }
    final bool admin = await _adminClaimService.userIsSupportAdmin(
      forceRefresh: true,
    );
    if (mounted) {
      setState(() {
        _checking = false;
        _allowed = admin;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          AppText.t(context, 'แอดมิน: กล่องข้อความ', 'Admin: support inbox'),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _checking
            ? const Center(child: CircularProgressIndicator())
            : !_allowed
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    AppText.t(
                      context,
                      'บัญชีนี้ไม่มีสิทธิ์แอดมิน (ต้องตั้ง custom claim admin ใน Firebase)',
                      'This account is not an admin (set the Firebase custom claim admin).',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: SegmentedButton<_InboxFilter>(
                      segments: <ButtonSegment<_InboxFilter>>[
                        ButtonSegment<_InboxFilter>(
                          value: _InboxFilter.open,
                          label: Text(AppText.t(context, 'เปิด', 'Open')),
                        ),
                        ButtonSegment<_InboxFilter>(
                          value: _InboxFilter.replied,
                          label: Text(AppText.t(context, 'ตอบแล้ว', 'Replied')),
                        ),
                        ButtonSegment<_InboxFilter>(
                          value: _InboxFilter.closed,
                          label: Text(AppText.t(context, 'ปิดแล้ว', 'Closed')),
                        ),
                        ButtonSegment<_InboxFilter>(
                          value: _InboxFilter.all,
                          label: Text(AppText.t(context, 'ทั้งหมด', 'All')),
                        ),
                      ],
                      selected: <_InboxFilter>{_filter},
                      onSelectionChanged: (Set<_InboxFilter> next) {
                        setState(() => _filter = next.first);
                      },
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<List<SupportTicketModel>>(
                      stream: _streamForFilter(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final List<SupportTicketModel> tickets =
                            snapshot.data ?? const <SupportTicketModel>[];
                        if (tickets.isEmpty) {
                          return Center(
                            child: Text(
                              AppText.t(
                                context,
                                'ไม่มีคำขอในหมวดนี้',
                                'No tickets in this view.',
                              ),
                            ),
                          );
                        }
                        final String locale = AppText.isThai(context)
                            ? 'th'
                            : 'en';
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: tickets.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final SupportTicketModel t = tickets[index];
                            final DateTime? updated =
                                t.updatedAt ?? t.createdAt;
                            final String when = updated != null
                                ? DateFormat(
                                    'd MMM yyyy, HH:mm',
                                    locale,
                                  ).format(updated)
                                : '-';
                            return Card(
                              child: ListTile(
                                title: Text(
                                  t.subject,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${supportTicketCategoryLabel(context, t.category)} · $when\n${AppText.t(context, 'ผู้ใช้', 'User')}: ${t.createdBy}',
                                  maxLines: 3,
                                ),
                                isThreeLine: true,
                                trailing: _StatusDot(status: t.status),
                                onTap: () {
                                  Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) => SupportTicketThreadScreen(
                                        ticketId: t.ticketId,
                                        forceAdmin: true,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

enum _InboxFilter { open, replied, closed, all }

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    Color c;
    switch (status) {
      case 'replied':
        c = AppColors.primaryGreen;
        break;
      case 'closed':
        c = Colors.grey;
        break;
      case 'open':
      default:
        c = Colors.orange.shade800;
    }
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
  }
}
