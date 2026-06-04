import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../services/admin_user_management_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/language_menu_button.dart';

class AdminUserModerationScreen extends StatefulWidget {
  const AdminUserModerationScreen({super.key});

  @override
  State<AdminUserModerationScreen> createState() =>
      _AdminUserModerationScreenState();
}

class _AdminUserModerationScreenState extends State<AdminUserModerationScreen> {
  final AdminUserManagementService _service = AdminUserManagementService();
  final TextEditingController _uid = TextEditingController();
  final TextEditingController _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _uid.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _run({required bool disabled}) async {
    if (_busy) return;
    final String uid = _uid.text.trim();
    if (uid.isEmpty) {
      _snack(AppText.t(context, 'กรุณากรอก UID', 'Please enter a UID.'));
      return;
    }

    setState(() => _busy = true);
    try {
      final bool ok = await _service.setUserDisabled(
        uid: uid,
        disabled: disabled,
        reason: disabled ? _reason.text.trim() : null,
      );
      if (!mounted) return;
      _snack(
        ok
            ? (disabled
                  ? AppText.t(context, 'บล็อกบัญชีแล้ว', 'User blocked.')
                  : AppText.t(context, 'ปลดบล็อกแล้ว', 'User unblocked.'))
            : AppText.t(
                context,
                'ทำรายการไม่สำเร็จ (ตรวจสอบสิทธิ์แอดมิน/ฟังก์ชัน)',
                'Action failed (check admin claim / functions deploy).',
              ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          AppText.t(context, 'แอดมิน: จัดการผู้ใช้', 'Admin: User moderation'),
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
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                AppText.t(
                  context,
                  'Hard block จะปิดการเข้าสู่ระบบของผู้ใช้ (Firebase Auth disabled).',
                  'Hard block disables user sign-in (Firebase Auth disabled).',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _uid,
                decoration: InputDecoration(
                  labelText: AppText.t(context, 'UID เป้าหมาย', 'Target UID'),
                  border: const OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                decoration: InputDecoration(
                  labelText: AppText.t(
                    context,
                    'เหตุผล (สำหรับบล็อก) — ไม่บังคับ',
                    'Reason (for block) — optional',
                  ),
                  border: const OutlineInputBorder(),
                ),
                minLines: 1,
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : () => _run(disabled: true),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : const Icon(Icons.block),
                label: Text(AppText.t(context, 'บล็อกบัญชี', 'Hard block user')),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _run(disabled: false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryGreen,
                  side: const BorderSide(color: AppColors.primaryGreen),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.lock_open_outlined),
                label: Text(AppText.t(context, 'ปลดบล็อก', 'Unblock user')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

