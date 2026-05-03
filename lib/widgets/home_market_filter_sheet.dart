import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/listing_categories.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';

/// Multi-select regions (Thai keys). Returns updated set on Apply, or null if cancelled.
Future<Set<String>?> showHomeRegionFilterSheet({
  required BuildContext context,
  required Set<String> initialSelected,
}) {
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) {
      return _MultiSelectFilterSheet(
        title: AppText.t(sheetContext, 'เลือกภูมิภาค', 'Select regions'),
        subtitle: AppText.t(
          sheetContext,
          'เลือกได้หลายภูมิภาค หรือเว้นว่างเพื่อดูทั้งหมด',
          'Pick one or more, or leave all off to show every region.',
        ),
        orderedKeys: thaiRegions,
        labelBuilder: (String key) => regionLabel(sheetContext, key),
        initialSelected: initialSelected,
      );
    },
  );
}

/// Multi-select main listing categories (Thai keys). Returns updated set on Apply, or null if cancelled.
Future<Set<String>?> showHomeCategoryFilterSheet({
  required BuildContext context,
  required Set<String> initialSelected,
}) {
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) {
      return _MultiSelectFilterSheet(
        title: AppText.t(sheetContext, 'เลือกหมวดหมู่', 'Select categories'),
        subtitle: AppText.t(
          sheetContext,
          'เลือกได้หลายหมวด หรือเว้นว่างเพื่อดูทุกหมวด',
          'Pick one or more, or leave all off to show every category.',
        ),
        orderedKeys: listingMainCategories,
        labelBuilder: (String key) => categoryLabel(sheetContext, key),
        initialSelected: initialSelected,
      );
    },
  );
}

class _MultiSelectFilterSheet extends StatefulWidget {
  const _MultiSelectFilterSheet({
    required this.title,
    required this.subtitle,
    required this.orderedKeys,
    required this.labelBuilder,
    required this.initialSelected,
  });

  final String title;
  final String subtitle;
  final List<String> orderedKeys;
  final String Function(String key) labelBuilder;
  final Set<String> initialSelected;

  @override
  State<_MultiSelectFilterSheet> createState() => _MultiSelectFilterSheetState();
}

class _MultiSelectFilterSheetState extends State<_MultiSelectFilterSheet> {
  late Set<String> _draft;

  @override
  void initState() {
    super.initState();
    _draft = Set<String>.from(widget.initialSelected);
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset + 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              widget.subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.black54),
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.5,
            ),
            child: ListView(
              shrinkWrap: true,
              children: <Widget>[
                for (final String key in widget.orderedKeys)
                  CheckboxListTile(
                    value: _draft.contains(key),
                    onChanged: (bool? on) {
                      setState(() {
                        if (on == true) {
                          _draft.add(key);
                        } else {
                          _draft.remove(key);
                        }
                      });
                    },
                    title: Text(widget.labelBuilder(key)),
                    activeColor: AppColors.primaryGreen,
                    checkColor: AppColors.white,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: <Widget>[
                TextButton(
                  onPressed: () {
                    setState(_draft.clear);
                  },
                  child: Text(AppText.t(context, 'ล้างตัวเลือก', 'Clear')),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(Set<String>.from(_draft)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: AppColors.white,
                  ),
                  child: Text(AppText.t(context, 'นำไปใช้', 'Apply')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
