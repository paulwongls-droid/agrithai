import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../constants/support_ticket_categories.dart';
import '../l10n/app_text.dart';
import '../models/support_message_model.dart';
import '../models/support_ticket_model.dart';
import '../services/admin_claim_service.dart';
import '../services/support_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/language_menu_button.dart';

class SupportTicketThreadScreen extends StatefulWidget {
  const SupportTicketThreadScreen({
    super.key,
    required this.ticketId,
    this.forceAdmin = false,
  });

  final String ticketId;

  /// When opened from the admin inbox, replies are sent as `admin` without re-checking the token.
  final bool forceAdmin;

  @override
  State<SupportTicketThreadScreen> createState() =>
      _SupportTicketThreadScreenState();
}

class _SupportTicketThreadScreenState extends State<SupportTicketThreadScreen> {
  final SupportService _supportService = SupportService();
  final AdminClaimService _adminClaimService = AdminClaimService();
  final TextEditingController _composer = TextEditingController();
  bool _sending = false;
  bool? _isAdmin;

  List<_CannedReply> _cannedReplies(BuildContext context) {
    return <_CannedReply>[
      _CannedReply(
        label: AppText.t(context, 'ตอบรับเรื่อง', 'Acknowledgement'),
        text: AppText.t(
          context,
          'ขอบคุณที่ติดต่อเรา ทีมงานได้รับคำขอแล้ว และจะตอบกลับโดยเร็วที่สุด',
          'Thanks for reaching out. We’ve received your request and will get back to you as soon as possible.',
        ),
      ),
      _CannedReply(
        label: AppText.t(context, 'ขอข้อมูลเพิ่ม', 'Need more info'),
        text: AppText.t(
          context,
          'เพื่อให้ทีมงานตรวจสอบได้เร็วขึ้น กรุณาส่ง: (1) รูป/วิดีโอหน้าจอ (2) เวลาเกิดเหตุ (3) ขั้นตอนที่ทำก่อนเจอปัญหา และ (4) รายละเอียดที่เกี่ยวข้อง (เช่น Listing ID/Transaction ID)',
          'To help us investigate, please share: (1) screenshots/screen recording, (2) time it happened, (3) steps before the issue, and (4) related details (e.g., Listing ID/Transaction ID).',
        ),
      ),
      _CannedReply(
        label: AppText.t(
          context,
          'Listing: ไม่พบ/ข้อมูลไม่ถูกต้อง',
          'Listing: not found / wrong details',
        ),
        text: AppText.t(
          context,
          'กรุณาส่ง Listing ID (หรือรูปหน้าประกาศ) และแจ้งว่าปัญหาเกิดบน Wi‑Fi หรือมือถือ รวมถึงมีการแก้ไขประกาศล่าสุดเมื่อใด',
          'Please share the Listing ID (or a screenshot of the listing) and whether this happens on Wi‑Fi or mobile data. Also tell us when you last edited the listing.',
        ),
      ),
      _CannedReply(
        label: AppText.t(
          context,
          'Listing: สร้าง/แก้ไขไม่ได้',
          'Listing: cannot create/edit',
        ),
        text: AppText.t(
          context,
          'กรุณาส่งวิดีโอหน้าจอตั้งแต่เริ่มจนเจอปัญหา พร้อมข้อความ error ที่แสดง (ถ้ามี) และจำนวนรูปที่อัปโหลด',
          'Please send a screen recording from start to the error, the exact error message (if any), and how many photos you tried uploading.',
        ),
      ),
      _CannedReply(
        label: AppText.t(
          context,
          'Payment: จ่ายแล้วสถานะไม่อัปเดต',
          'Payment: paid but not updated',
        ),
        text: AppText.t(
          context,
          'กรุณาส่ง Transaction ID (ถ้ามี), วิธีชำระเงิน, จำนวนเงิน, วันเวลา และรูปหลักฐาน/ใบเสร็จ เพื่อให้ทีมงานตรวจสอบสถานะ',
          'Please share the Transaction ID (if shown), payment method, amount, date/time, and a screenshot of the payment confirmation/receipt so we can verify the status.',
        ),
      ),
      _CannedReply(
        label: AppText.t(
          context,
          'Abuse: รับเรื่อง',
          'Abuse: report acknowledged',
        ),
        text: AppText.t(
          context,
          'ขอบคุณที่แจ้งเรื่อง กรุณาส่ง Listing ID/User ID ที่เกี่ยวข้องและหลักฐาน (รูป/ข้อความ) ทีมงานจะตรวจสอบและดำเนินการตามเหมาะสม (อาจไม่สามารถแจ้งผลละเอียดได้)',
          'Thank you for reporting this. Please share the Listing ID/User ID involved and evidence (screenshots/messages). We’ll review and take appropriate action (we may not be able to share detailed outcomes).',
        ),
      ),
      _CannedReply(
        label: AppText.t(
          context,
          'ปิดงาน/ยืนยันผล',
          'Confirm resolution + close',
        ),
        text: AppText.t(
          context,
          'ทีมงานได้ดำเนินการแล้ว กรุณาลองอีกครั้งและยืนยันผล หากเรียบร้อยเราจะปิดคำขอนี้',
          'We’ve taken action on this. Please try again and confirm—if it’s working, we’ll close this request.',
        ),
      ),
    ];
  }

  void _insertCannedReply(_CannedReply reply) {
    final String next = reply.text.trim();
    if (next.isEmpty) return;
    final String existing = _composer.text.trim();
    _composer.text = existing.isEmpty ? next : '$existing\n\n$next';
    _composer.selection = TextSelection.fromPosition(
      TextPosition(offset: _composer.text.length),
    );
  }

  @override
  void initState() {
    super.initState();
    _resolveAdmin();
  }

  Future<void> _resolveAdmin() async {
    if (widget.forceAdmin) {
      if (mounted) setState(() => _isAdmin = true);
      return;
    }
    final bool admin = await _adminClaimService.userIsSupportAdmin();
    if (mounted) setState(() => _isAdmin = admin);
  }

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final String text = _composer.text.trim();
    if (text.isEmpty) return;
    if (text.length > 1000) {
      _snack(AppText.t(context, 'ข้อความยาวเกินไป', 'Message is too long.'));
      return;
    }
    final bool admin = _isAdmin == true;
    setState(() => _sending = true);
    try {
      await _supportService.sendMessage(
        ticketId: widget.ticketId,
        senderId: user.uid,
        senderRole: admin ? 'admin' : 'user',
        text: text,
      );
      if (mounted) _composer.clear();
    } on FirebaseException catch (e) {
      if (mounted) {
        _snack(
          AppText.t(
            context,
            'ส่งไม่สำเร็จ: ${e.message ?? e.code}',
            'Could not send: ${e.message ?? e.code}',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _snack(AppText.t(context, 'ส่งไม่สำเร็จ', 'Could not send.'));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirmClose(SupportTicketModel ticket) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final bool admin = _isAdmin == true;
    if (!admin && ticket.createdBy != user.uid) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(AppText.t(ctx, 'ปิดคำขอ', 'Close request')),
          content: Text(
            AppText.t(
              ctx,
              'ต้องการปิดคำขอนี้หรือไม่? คุณยังเปิดคำขอใหม่ได้ภายหลัง',
              'Close this request? You can open a new one anytime.',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(AppText.t(ctx, 'ยกเลิก', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
              ),
              child: Text(AppText.t(ctx, 'ปิด', 'Close')),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) return;
    try {
      await _supportService.closeTicket(ticketId: widget.ticketId);
    } on FirebaseException catch (e) {
      if (mounted) {
        _snack(
          AppText.t(
            context,
            'ปิดไม่สำเร็จ: ${e.message ?? e.code}',
            'Could not close: ${e.message ?? e.code}',
          ),
        );
      }
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  bool _canCompose(SupportTicketModel? ticket, bool admin) {
    if (ticket == null) return false;
    if (admin) return true;
    return ticket.status != 'closed';
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String locale = AppText.isThai(context) ? 'th' : 'en';

    return StreamBuilder<SupportTicketModel?>(
      stream: _supportService.watchTicket(widget.ticketId),
      builder: (context, ticketSnap) {
        final SupportTicketModel? ticket = ticketSnap.data;
        final bool admin = _isAdmin == true;
        final bool loadingTicket =
            ticketSnap.connectionState == ConnectionState.waiting &&
            ticket == null;

        if (ticketSnap.hasError) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: AppColors.white,
              title: BrandedAppBarTitle(
                AppText.t(context, 'สนับสนุน', 'Support'),
              ),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  AppText.t(
                    context,
                    'โหลดไม่สำเร็จหรือไม่มีสิทธิ์ดูคำขอนี้',
                    'Could not load this request or access was denied.',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: AppColors.white,
            title: BrandedAppBarTitle(
              ticket?.subject ?? AppText.t(context, 'สนับสนุน', 'Support'),
            ),
            actions: <Widget>[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: LanguageMenuButton(iconColor: AppColors.white),
              ),
              if (user != null &&
                  ticket != null &&
                  ticket.status != 'closed' &&
                  (admin || ticket.createdBy == user.uid))
                IconButton(
                  icon: const Icon(Icons.task_alt_outlined),
                  tooltip: AppText.t(context, 'ปิดคำขอ', 'Close request'),
                  onPressed: () => _confirmClose(ticket),
                ),
            ],
          ),
          body: loadingTicket
              ? const Center(child: CircularProgressIndicator())
              : ticket == null
              ? Center(
                  child: Text(
                    AppText.t(context, 'ไม่พบคำขอ', 'Request not found.'),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (admin)
                      Material(
                        color: AppColors.primaryTint12,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          child: Text(
                            '${AppText.t(context, 'ผู้ใช้', 'User')}: ${ticket.createdBy}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          Chip(
                            label: Text(
                              supportTicketCategoryLabel(
                                context,
                                ticket.category,
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: AppColors.primaryTint06,
                          ),
                          if (ticket.listingId.isNotEmpty)
                            Chip(
                              label: Text(
                                '${AppText.t(context, 'ประกาศ', 'Listing')}: ${ticket.listingId}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: StreamBuilder<List<SupportMessageModel>>(
                        stream: _supportService.watchMessages(
                          ticketId: widget.ticketId,
                        ),
                        builder: (context, msgSnap) {
                          if (msgSnap.connectionState ==
                                  ConnectionState.waiting &&
                              !msgSnap.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          final List<SupportMessageModel> msgs =
                              msgSnap.data ?? const <SupportMessageModel>[];
                          return ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                            itemCount: msgs.length,
                            itemBuilder: (context, i) {
                              final SupportMessageModel m = msgs[i];
                              final bool mine =
                                  user != null && m.senderId == user.uid;
                              final bool fromAdmin = m.senderRole == 'admin';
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
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * 0.82,
                                  ),
                                  decoration: BoxDecoration(
                                    color: fromAdmin
                                        ? Colors.deepPurple.shade50
                                        : (mine
                                              ? AppColors.primaryTint12
                                              : Colors.grey.shade200),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        fromAdmin
                                            ? AppText.t(
                                                context,
                                                'ทีมงาน',
                                                'Support',
                                              )
                                            : (mine
                                                  ? AppText.t(
                                                      context,
                                                      'คุณ',
                                                      'You',
                                                    )
                                                  : AppText.t(
                                                      context,
                                                      'ผู้ใช้',
                                                      'User',
                                                    )),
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
                    if (user != null && _canCompose(ticket, admin))
                      SafeArea(
                        top: false,
                        child: Material(
                          elevation: 8,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: <Widget>[
                                if (admin) ...<Widget>[
                                  PopupMenuButton<_CannedReply>(
                                    tooltip: AppText.t(
                                      context,
                                      'ข้อความสำเร็จรูป',
                                      'Canned replies',
                                    ),
                                    icon: const Icon(
                                      Icons.auto_awesome_outlined,
                                    ),
                                    onSelected: _insertCannedReply,
                                    itemBuilder: (ctx) {
                                      return <PopupMenuEntry<_CannedReply>>[
                                        for (final _CannedReply r
                                            in _cannedReplies(ctx))
                                          PopupMenuItem<_CannedReply>(
                                            value: r,
                                            child: Text(r.label),
                                          ),
                                      ];
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: TextField(
                                    controller: _composer,
                                    minLines: 1,
                                    maxLines: 5,
                                    maxLength: 1000,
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
                      )
                    else if (ticket.status == 'closed')
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            AppText.t(
                              context,
                              'คำขอนี้ปิดแล้ว หากต้องการความช่วยเหลือเพิ่มเติม โปรดเปิดคำขอใหม่จากโปรไฟล์',
                              'This request is closed. Open a new request from your profile if you need more help.',
                            ),
                            style: TextStyle(color: Colors.grey.shade800),
                          ),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _CannedReply {
  const _CannedReply({required this.label, required this.text});

  final String label;
  final String text;
}
