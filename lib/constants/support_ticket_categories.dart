import 'package:flutter/widgets.dart';

import '../l10n/app_text.dart';

/// Stored in Firestore as [SupportTicketModel.category].
const List<String> supportTicketCategoryKeys = <String>[
  'account',
  'listing',
  'offer',
  'transaction',
  'abuse',
  'other',
];

String supportTicketCategoryLabel(BuildContext context, String key) {
  switch (key) {
    case 'account':
      return AppText.t(context, 'บัญชีและการเข้าสู่ระบบ', 'Account & sign-in');
    case 'listing':
      return AppText.t(context, 'ประกาศขาย/ซื้อ', 'Listings');
    case 'offer':
      return AppText.t(context, 'ข้อเสนอราคา', 'Offers');
    case 'transaction':
      return AppText.t(context, 'การซื้อขาย', 'Transactions');
    case 'abuse':
      return AppText.t(context, 'รายงานการละเมิด', 'Report abuse');
    case 'other':
    default:
      return AppText.t(context, 'อื่น ๆ', 'Other');
  }
}
