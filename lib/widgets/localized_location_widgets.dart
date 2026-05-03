import 'package:flutter/material.dart';

import '../constants/thai_provinces.dart';
import 'app_form_widgets.dart';

/// Single-line “district, province” using canonical Thai codes from Firestore.
///
/// Use anywhere you show listing or profile location so language matches the app.
class LocalizedLocationSummary extends StatelessWidget {
  const LocalizedLocationSummary({
    super.key,
    required this.province,
    required this.amphoe,
    this.style,
    this.textAlign,
    this.maxLines = 2,
    this.overflow = TextOverflow.ellipsis,
    this.emptyLabel = '-',

    /// When true, shows `"$emptyLabel, Province"` or `"District, $emptyLabel"` if one side is missing
    /// (typical listing-detail row). When false, omits empty parts (compact for chips / notifications).
    this.useDashForEmptyParts = false,
  });

  final String province;
  final String amphoe;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int maxLines;
  final TextOverflow overflow;
  final String emptyLabel;
  final bool useDashForEmptyParts;

  @override
  Widget build(BuildContext context) {
    final Locale locale = Localizations.localeOf(context);
    final String text;
    if (useDashForEmptyParts) {
      final String p = province.trim();
      final String a = amphoe.trim();
      final String pOut = p.isEmpty
          ? emptyLabel
          : provinceLabelForLocale(locale, p);
      final String aOut = a.isEmpty
          ? emptyLabel
          : amphoeLabelForLocale(locale, a, province: p);
      text = '$aOut, $pOut';
    } else {
      text = locationSummaryForLocale(
        locale,
        province: province,
        amphoe: amphoe,
        emptyPlaceholder: emptyLabel,
      );
    }
    return Text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

/// Province-only line (e.g. future map chips, compact filters).
class LocalizedProvinceText extends StatelessWidget {
  const LocalizedProvinceText({
    super.key,
    required this.provinceCode,
    this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  /// Thai canonical value from `thaiProvinces` / Firestore.
  final String provinceCode;
  final TextStyle? style;
  final int maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    return Text(
      provinceLabel(context, provinceCode),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

/// [FilterChip] / search-style filter: label follows locale; [value] stays Thai for queries.
///
/// Example:
/// ```dart
/// LocationProvinceFilterChip(
///   provinceCode: code,
///   selected: _filterProvince == code,
///   onSelected: (_) => setState(() => _filterProvince = code),
/// )
/// ```
class LocationProvinceFilterChip extends StatelessWidget {
  const LocationProvinceFilterChip({
    super.key,
    required this.provinceCode,
    required this.selected,
    required this.onSelected,
    this.avatar,
    this.showCheckmark = true,
  });

  final String provinceCode;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final Widget? avatar;
  final bool showCheckmark;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      avatar: avatar,
      showCheckmark: showCheckmark,
      label: Text(provinceLabel(context, provinceCode)),
      selected: selected,
      onSelected: onSelected,
    );
  }
}

class RegionProvinceDistrictSelector extends StatelessWidget {
  const RegionProvinceDistrictSelector({
    super.key,
    required this.selectedRegion,
    required this.selectedProvince,
    required this.selectedAmphoe,
    required this.onRegionChanged,
    required this.onProvinceChanged,
    required this.onAmphoeChanged,
    this.requiredMark = '',
    this.allowEmptyRegion = false,
    this.allowEmptyProvince = false,
    /// When false, only province and district are shown; province list is all
    /// of Thailand ([thaiProvinces]). Region is implied by the chosen province.
    this.showRegionSelector = true,
    required this.regionLabelText,
    required this.provinceLabelText,
    required this.districtLabelText,
    required this.allRegionsLabelText,
    required this.allProvincesLabelText,
  });

  final String? selectedRegion;
  final String? selectedProvince;
  final String? selectedAmphoe;
  final ValueChanged<String?> onRegionChanged;
  final ValueChanged<String?> onProvinceChanged;
  final ValueChanged<String?> onAmphoeChanged;
  final String requiredMark;
  final bool allowEmptyRegion;
  final bool allowEmptyProvince;
  final bool showRegionSelector;
  final String regionLabelText;
  final String provinceLabelText;
  final String districtLabelText;
  final String allRegionsLabelText;
  final String allProvincesLabelText;

  @override
  Widget build(BuildContext context) {
    final List<String> provinces = showRegionSelector
        ? provincesForRegion(selectedRegion)
        : thaiProvinces;
    final List<String> amphoeOptions = selectedProvince != null
        ? (thaiAmphoe[selectedProvince!] ?? const <String>[])
        : const <String>[];

    final List<String> regionOptions = <String>[
      if (allowEmptyRegion) '',
      ...thaiRegions,
    ];
    final List<String> provinceOptions = <String>[
      if (allowEmptyProvince) '',
      ...provinces,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showRegionSelector) ...<Widget>[
          AppSearchableDropdownField<String>(
            value: selectedRegion,
            labelText: requiredMark.isEmpty
                ? regionLabelText
                : '$regionLabelText $requiredMark',
            options: regionOptions,
            optionLabelBuilder: (String value) {
              if (value.isEmpty) return allRegionsLabelText;
              return regionLabel(context, value);
            },
            onChanged: onRegionChanged,
          ),
          const SizedBox(height: 12),
        ],
        AppSearchableDropdownField<String>(
          value: selectedProvince,
          labelText: requiredMark.isEmpty
              ? provinceLabelText
              : '$provinceLabelText $requiredMark',
          options: provinceOptions,
          enabled: showRegionSelector
              ? (selectedRegion != null || allowEmptyRegion)
              : true,
          optionLabelBuilder: (String value) {
            if (value.isEmpty) return allProvincesLabelText;
            return provinceLabel(context, value);
          },
          onChanged: onProvinceChanged,
        ),
        const SizedBox(height: 12),
        AppSearchableDropdownField<String>(
          value: selectedAmphoe,
          labelText: districtLabelText,
          options: amphoeOptions,
          enabled: amphoeOptions.isNotEmpty,
          optionLabelBuilder: (String value) => amphoeLabel(
            context,
            value,
            province: selectedProvince,
          ),
          onChanged: onAmphoeChanged,
        ),
      ],
    );
  }
}
