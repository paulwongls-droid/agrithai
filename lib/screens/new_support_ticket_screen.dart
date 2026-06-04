import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/support_ticket_categories.dart';
import '../l10n/app_text.dart';
import '../services/support_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/app_form_widgets.dart';
import '../widgets/language_menu_button.dart';

class NewSupportTicketScreen extends StatefulWidget {
  const NewSupportTicketScreen({super.key, this.listingId, this.listingTitle});

  final String? listingId;
  final String? listingTitle;

  @override
  State<NewSupportTicketScreen> createState() => _NewSupportTicketScreenState();
}

class _NewSupportTicketScreenState extends State<NewSupportTicketScreen> {
  final SupportService _supportService = SupportService();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  String _category = supportTicketCategoryKeys.first;
  bool _submitting = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final String subject = _subjectController.text.trim();
    final String message = _messageController.text.trim();
    if (subject.isEmpty) {
      _snack(AppText.t(context, 'กรุณากรอกหัวข้อ', 'Please enter a subject.'));
      return;
    }
    if (message.isEmpty) {
      _snack(AppText.t(context, 'กรุณากรอกข้อความ', 'Please enter a message.'));
      return;
    }
    if (message.length > 1000) {
      _snack(
        AppText.t(
          context,
          'ข้อความยาวเกินไป (สูงสุด 1,000 ตัวอักษร)',
          'Message is too long (max 1,000 characters).',
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final String? id = await _supportService.createTicket(
        createdBy: user.uid,
        category: _category,
        subject: subject,
        firstMessage: message,
        listingId: widget.listingId ?? '',
      );
      if (!mounted) return;
      if (id == null) {
        _snack(
          AppText.t(
            context,
            'ส่งคำขอไม่สำเร็จ กรุณาลองใหม่',
            'Could not submit. Please try again.',
          ),
        );
        return;
      }
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          return AlertDialog(
            title: Text(AppText.t(ctx, 'ขอบคุณ', 'Thank you')),
            content: Text(
              AppText.t(
                ctx,
                'ขอบคุณสำหรับคำถามของคุณ และโปรดให้เวลาทีมงานสักครู่เพื่อจะติดต่อกลับ',
                'Thank you for your query and please allow us sometime to get back to you.',
              ),
            ),
            actions: <Widget>[
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                ),
                child: Text(AppText.t(ctx, 'ตกลง', 'OK')),
              ),
            ],
          );
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop<bool>(true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          AppText.t(context, 'ติดต่อฝ่ายสนับสนุน', 'Contact support'),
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
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              AppText.t(
                context,
                'เรามักตอบกลับภายใน 2–3 วันทำการ (ไม่ใช่แชทสด)',
                'We usually reply within 2–3 business days (not live chat).',
              ),
              style: TextStyle(color: Colors.grey.shade700, height: 1.35),
            ),
            if (widget.listingId != null &&
                widget.listingId!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryTint06,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      AppText.t(
                        context,
                        'ประกาศที่เกี่ยวข้อง',
                        'Related listing',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.listingTitle?.trim().isNotEmpty == true
                          ? widget.listingTitle!.trim()
                          : widget.listingId!,
                      style: const TextStyle(fontSize: 13),
                    ),
                    Text(
                      'ID: ${widget.listingId}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            InputDecorator(
              decoration: InputDecoration(
                labelText: AppText.t(context, 'หมวดหมู่', 'Category'),
                border: AppFormWidgets.defaultInputBorder,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _category,
                  isExpanded: true,
                  items: <DropdownMenuItem<String>>[
                    for (final String k in supportTicketCategoryKeys)
                      DropdownMenuItem<String>(
                        value: k,
                        child: Text(supportTicketCategoryLabel(context, k)),
                      ),
                  ],
                  onChanged: (String? v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _subjectController,
              labelText: AppText.t(context, 'หัวข้อ', 'Subject'),
              maxLength: 120,
            ),
            const SizedBox(height: 8),
            AppTextField(
              controller: _messageController,
              labelText: AppText.t(context, 'รายละเอียด', 'Message'),
              maxLines: 6,
              maxLength: 1000,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: AppColors.white,
                minimumSize: const Size.fromHeight(48),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : Text(AppText.t(context, 'ส่งคำขอ', 'Submit')),
            ),
          ],
        ),
      ),
    );
  }
}
