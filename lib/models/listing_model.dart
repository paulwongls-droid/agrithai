import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/thai_provinces.dart';

class ListingModel {
  final String listingId;
  final String sellerId;
  final String sellerName;
  final String sellerPhone;
  final String sellerLine;
  final String category;
  final String subCategory;
  final String title;
  final String description;
  final double price;
  final String priceUnit;
  final double quantity;
  final String quantityUnit;
  /// When true, future versions may auto-deduct remaining quantity per transaction.
  /// Currently used for validation only.
  final bool autoDeductEnabled;
  final List<String> images;
  final String province;
  final String amphoe;
  /// Thai region key ([thaiRegions]) denormalized from [province] for queries.
  final String region;
  final String status;
  final bool isFeatured;
  final int viewCount;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final DateTime? soldAt;

  const ListingModel({
    required this.listingId,
    required this.sellerId,
    required this.sellerName,
    required this.sellerPhone,
    required this.sellerLine,
    required this.category,
    required this.subCategory,
    required this.title,
    required this.description,
    required this.price,
    required this.priceUnit,
    required this.quantity,
    required this.quantityUnit,
    this.autoDeductEnabled = false,
    required this.images,
    required this.province,
    required this.amphoe,
    this.region = '',
    required this.status,
    required this.isFeatured,
    required this.viewCount,
    required this.createdAt,
    required this.expiresAt,
    required this.soldAt,
  });

  factory ListingModel.fromMap(
    Map<String, dynamic> map, {
    required String listingId,
  }) {
    return ListingModel(
      listingId: listingId,
      sellerId: ((map['sellerId'] as String?) ?? '').trim(),
      sellerName: (map['sellerName'] as String?) ?? '',
      sellerPhone: (map['sellerPhone'] as String?) ?? '',
      sellerLine: (map['sellerLine'] as String?) ?? '',
      category: (map['category'] as String?) ?? '',
      subCategory: (map['subCategory'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      priceUnit: (map['priceUnit'] as String?) ?? '',
      quantity: (map['quantity'] as num?)?.toDouble() ?? 0.0,
      quantityUnit: (map['quantityUnit'] as String?) ?? '',
      autoDeductEnabled: (map['autoDeductEnabled'] as bool?) ?? false,
      images: ((map['images'] as List?) ?? const <dynamic>[])
          .map((item) => item.toString())
          .toList(),
      province: (map['province'] as String?) ?? '',
      amphoe: (map['amphoe'] as String?) ?? '',
      region: _regionFromMap(map),
      status: _normalizedListingStatus(map),
      isFeatured: (map['isFeatured'] as bool?) ?? false,
      viewCount: (map['viewCount'] as num?)?.toInt() ?? 0,
      createdAt: _parseDateTime(map['createdAt']),
      expiresAt: _parseDateTime(map['expiresAt']),
      soldAt: _parseDateTime(map['soldAt']),
    );
  }

  factory ListingModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ListingModel.fromMap(
      doc.data() ?? <String, dynamic>{},
      listingId: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'listingId': listingId,
      'sellerId': sellerId,
      'sellerName': sellerName,
      'sellerPhone': sellerPhone,
      'sellerLine': sellerLine,
      'category': category,
      'subCategory': subCategory,
      'title': title,
      'description': description,
      'price': price,
      'priceUnit': priceUnit,
      'quantity': quantity,
      'quantityUnit': quantityUnit,
      'autoDeductEnabled': autoDeductEnabled,
      'images': images,
      'province': province,
      'amphoe': amphoe,
      'region': region,
      'status': status,
      'isFeatured': isFeatured,
      'viewCount': viewCount,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'soldAt': soldAt != null ? Timestamp.fromDate(soldAt!) : null,
    };
  }

  ListingModel copyWith({
    String? listingId,
    String? sellerId,
    String? sellerName,
    String? sellerPhone,
    String? sellerLine,
    String? category,
    String? subCategory,
    String? title,
    String? description,
    double? price,
    String? priceUnit,
    double? quantity,
    String? quantityUnit,
    bool? autoDeductEnabled,
    List<String>? images,
    String? province,
    String? amphoe,
    String? region,
    String? status,
    bool? isFeatured,
    int? viewCount,
    DateTime? createdAt,
    DateTime? expiresAt,
    DateTime? soldAt,
  }) {
    return ListingModel(
      listingId: listingId ?? this.listingId,
      sellerId: sellerId ?? this.sellerId,
      sellerName: sellerName ?? this.sellerName,
      sellerPhone: sellerPhone ?? this.sellerPhone,
      sellerLine: sellerLine ?? this.sellerLine,
      category: category ?? this.category,
      subCategory: subCategory ?? this.subCategory,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      priceUnit: priceUnit ?? this.priceUnit,
      quantity: quantity ?? this.quantity,
      quantityUnit: quantityUnit ?? this.quantityUnit,
      autoDeductEnabled: autoDeductEnabled ?? this.autoDeductEnabled,
      images: images ?? this.images,
      province: province ?? this.province,
      amphoe: amphoe ?? this.amphoe,
      region: region ?? this.region,
      status: status ?? this.status,
      isFeatured: isFeatured ?? this.isFeatured,
      viewCount: viewCount ?? this.viewCount,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      soldAt: soldAt ?? this.soldAt,
    );
  }
}

String _regionFromMap(Map<String, dynamic> map) {
  final String fromDoc = (map['region'] as String?)?.trim() ?? '';
  if (fromDoc.isNotEmpty) {
    return fromDoc;
  }
  final String province = (map['province'] as String?)?.trim() ?? '';
  return regionForProvince(province) ?? '';
}

/// Docs may omit [status]; treat as active unless [soldAt] implies sold.
String _normalizedListingStatus(Map<String, dynamic> map) {
  final String s = ((map['status'] as String?) ?? '').trim();
  if (s.isNotEmpty) {
    return s;
  }
  if (_parseDateTime(map['soldAt']) != null) {
    return 'sold';
  }
  return 'active';
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}
