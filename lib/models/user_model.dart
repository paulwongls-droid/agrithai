import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/listing_categories.dart';

class UserModel {
  final String uid;
  final String displayName;
  final String phone;
  final String lineId;
  final String province;
  final String amphoe;
  /// Main marketplace category keys (Thai), subset of [listingMainCategories].
  final List<String> farmInterestCategories;
  final String profileImage;
  final DateTime? createdAt;
  final bool isActive;

  const UserModel({
    required this.uid,
    required this.displayName,
    required this.phone,
    this.lineId = '',
    required this.province,
    required this.amphoe,
    this.farmInterestCategories = const <String>[],
    required this.profileImage,
    required this.createdAt,
    required this.isActive,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, {required String uid}) {
    return UserModel(
      uid: uid,
      displayName: (map['displayName'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      lineId: (map['lineId'] as String?) ?? '',
      province: (map['province'] as String?) ?? '',
      amphoe: (map['amphoe'] as String?) ?? '',
      farmInterestCategories: _farmInterestsFromMap(map),
      profileImage: (map['profileImage'] as String?) ?? '',
      createdAt: _parseDateTime(map['createdAt']),
      isActive: (map['isActive'] as bool?) ?? true,
    );
  }

  factory UserModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    return UserModel.fromMap(doc.data() ?? <String, dynamic>{}, uid: doc.id);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'displayName': displayName,
      'phone': phone,
      'lineId': lineId,
      'province': province,
      'amphoe': amphoe,
      'farmInterestCategories': farmInterestCategories,
      'profileImage': profileImage,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'isActive': isActive,
    };
  }

  UserModel copyWith({
    String? uid,
    String? displayName,
    String? phone,
    String? lineId,
    String? province,
    String? amphoe,
    List<String>? farmInterestCategories,
    String? profileImage,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      lineId: lineId ?? this.lineId,
      province: province ?? this.province,
      amphoe: amphoe ?? this.amphoe,
      farmInterestCategories:
          farmInterestCategories ?? this.farmInterestCategories,
      profileImage: profileImage ?? this.profileImage,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }
}

List<String> _farmInterestsFromMap(Map<String, dynamic> map) {
  final Set<String> allowed = listingMainCategories.toSet();
  final dynamic raw = map['farmInterestCategories'];
  if (raw is List) {
    final List<String> picked = <String>[];
    for (final Object? e in raw) {
      final String s = e?.toString().trim() ?? '';
      if (s.isNotEmpty && allowed.contains(s)) {
        picked.add(s);
      }
    }
    return listingMainCategories.where(picked.contains).toList();
  }
  final String legacy = (map['farmType'] as String?)?.trim() ?? '';
  switch (legacy) {
    case 'พืชผล':
      return <String>['พืชผักและผลไม้'];
    case 'ปศุสัตว์':
      return <String>['สัตว์เลี้ยงและปศุสัตว์'];
    case 'ผสม':
      return <String>['พืชผักและผลไม้', 'สัตว์เลี้ยงและปศุสัตว์'];
    default:
      return const <String>[];
  }
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}
