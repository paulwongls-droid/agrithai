import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../widgets/agrithai_brand.dart';

/// Open data / attribution for bundled geography (see also `docs/THIRD_PARTY_NOTICES.md`).
class ThirdPartyNoticesScreen extends StatelessWidget {
  const ThirdPartyNoticesScreen({super.key});

  static final Uri _geoRepo = Uri.parse(
    'https://github.com/thailand-geography-data/thailand-geography-json',
  );

  Future<void> _openRepo(BuildContext context) async {
    final bool ok = await launchUrl(
      _geoRepo,
      mode: LaunchMode.externalApplication,
    );
    if (!context.mounted || ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppText.t(context, 'ไม่สามารถเปิดลิงก์ได้', 'Could not open link.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          AppText.t(context, 'ข้อมูลแหล่งที่มา', 'Third-party notices'),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            Text(
              AppText.t(
                context,
                'ข้อมูลจังหวัดและอำเภอ',
                'Province & district data',
              ),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              AppText.t(
                context,
                'แอปใช้ข้อมูลจังหวัดและอำเภอจากโครงการเปิดบน GitHub '
                    '(สร้างไฟล์ assets/data/thai_amphoe.json ผ่าน tool/build_thai_amphoe_json.dart) '
                    'เพื่อการแสดงผลและเลือกที่อยู่เท่านั้น',
                'This app bundles province and district names derived from an open-data '
                    'GitHub project (see tools and assets/data/thai_amphoe.json) for display '
                    'and address selection only.',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppText.t(context, 'ที่เก็บโค้ดข้อมูล:', 'Source repository:'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            SelectionArea(
              child: Text(
                _geoRepo.toString(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _openRepo(context),
              child: Text(
                AppText.t(context, 'เปิดในเบราว์เซอร์', 'Open in browser'),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              AppText.t(context, 'การใช้งานเชิงพาณิชย์', 'Commercial use'),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              AppText.t(
                context,
                'โปรดตรวจสอบใบอนุญาต (license) ของที่เก็บข้อมูลต้นทางและปฏิบัติตามข้อกำหนด '
                    '(เช่น การแสดงที่มาในแอปหรือคำอธิบายใน Store) ก่อนเผยแพร่ผลิตภัณฑ์',
                'Review the upstream repository license and comply with any attribution '
                    'or notice requirements before distributing your product (e.g. app stores).',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppText.t(
                context,
                'รายละเอียดเพิ่มเติมอยู่ในไฟล์ docs/THIRD_PARTY_NOTICES.md ในโฟลเดอร์โปรเจกต์',
                'See docs/THIRD_PARTY_NOTICES.md in the project repository for more detail.',
              ),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
