import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_colors.dart';
import '../constants/listing_categories.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../services/listing_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/language_menu_button.dart';
import '../widgets/localized_location_widgets.dart';

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({super.key, required this.listingId});

  final String listingId;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  final ListingService _listingService = ListingService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  /// Carousel page for dots only — must not call [setState] here: parent
  /// rebuild runs [CarouselSlider.didUpdateWidget], which recreates [PageController]
  /// and breaks horizontal swipes.
  final ValueNotifier<int> _carouselImageIndex = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _listingService.incrementViewCount(widget.listingId);
  }

  @override
  void didUpdateWidget(ListingDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listingId != widget.listingId) {
      _carouselImageIndex.value = 0;
    }
  }

  @override
  void dispose() {
    _carouselImageIndex.dispose();
    super.dispose();
  }

  String _formatDate(DateTime? dateTime) {
    if (dateTime == null) return '-';
    final String locale = AppText.isThai(context) ? 'th' : 'en';
    return DateFormat('d MMM yyyy', locale).format(dateTime);
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'สัตว์เลี้ยงและปศุสัตว์':
      case 'ปศุสัตว์':
        return Icons.pets_outlined;
      case 'ปลาและสัตว์น้ำ':
        return Icons.waves_outlined;
      case 'พืชผักและผลไม้':
      case 'พืชผล':
        return Icons.eco_outlined;
      case 'เครื่องจักรกลการเกษตร':
      case 'เครื่องจักร':
        return Icons.agriculture_outlined;
      case 'ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์':
      case 'ปัจจัยการผลิต':
        return Icons.inventory_2_outlined;
      case 'ที่ดินและบริการ':
        return Icons.landscape_outlined;
      default:
        return Icons.category_outlined;
    }
  }

  bool _isExpired(ListingModel listing) {
    final expiresAt = listing.expiresAt;
    if (expiresAt == null) return false;
    return expiresAt.isBefore(DateTime.now());
  }

  String _statusText(ListingModel listing) {
    if (_isExpired(listing)) return AppText.t(context, 'หมดอายุ', 'Expired');
    if (listing.status == 'sold') return AppText.t(context, 'ขายแล้ว', 'Sold');
    if (listing.status == 'inactive') {
      return AppText.t(context, 'ปิดประกาศ', 'Inactive');
    }
    return AppText.t(context, 'กำลังขาย', 'Active');
  }

  Color _statusColor(ListingModel listing) {
    if (_isExpired(listing)) return Colors.grey.shade700;
    if (listing.status == 'sold') return Colors.orange.shade700;
    if (listing.status == 'inactive') return Colors.grey.shade700;
    return AppColors.primaryGreen;
  }

  Future<void> _openContact(ListingModel listing) async {
    if (listing.sellerLine.trim().isNotEmpty) {
      final String lineId = listing.sellerLine.trim().replaceFirst('@', '');
      final Uri lineUri = Uri.parse('line://ti/p/~$lineId');
      if (await canLaunchUrl(lineUri)) {
        await launchUrl(lineUri, mode: LaunchMode.externalApplication);
        return;
      }
      final Uri lineWebUri = Uri.parse('https://line.me/ti/p/~$lineId');
      if (await canLaunchUrl(lineWebUri)) {
        await launchUrl(lineWebUri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    final String phoneDigits = listing.sellerPhone.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );
    if (phoneDigits.isEmpty) {
      if (!mounted) return;
      _showSnack(
        AppText.t(
          context,
          'ไม่พบ LINE ID หรือเบอร์โทรของผู้ขาย',
          'Seller LINE ID and phone number are not available.',
        ),
      );
      return;
    }
    final Uri whatsappUri = Uri.parse('https://wa.me/$phoneDigits');
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      return;
    }
    if (!mounted) return;
    _showSnack(
      AppText.t(
        context,
        'ไม่สามารถเปิดแอป LINE/WhatsApp ได้',
        'Unable to open LINE/WhatsApp.',
      ),
    );
  }

  Future<void> _callSeller(ListingModel listing) async {
    final String phone = listing.sellerPhone.trim();
    if (phone.isEmpty) {
      _showSnack(
        AppText.t(
          context,
          'ไม่พบเบอร์โทรผู้ขาย',
          'Seller phone number not found.',
        ),
      );
      return;
    }
    final Uri callUri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(callUri)) {
      await launchUrl(callUri);
      return;
    }
    if (!mounted) return;
    _showSnack(
      AppText.t(
        context,
        'ไม่สามารถโทรออกได้ในอุปกรณ์นี้',
        'Calling is not supported on this device.',
      ),
    );
  }

  Future<void> _shareListing(ListingModel listing) async {
    final String message =
        'AgriThai: ${listing.title}\n'
        '${AppText.t(context, 'ราคา', 'Price')} ฿${listing.price.toStringAsFixed(0)} · ${priceUnitLabel(context, listing.priceUnit)}\n'
        '${AppText.t(context, 'จำนวน', 'Quantity')} ${listing.quantity} ${quantityUnitLabel(context, listing.quantityUnit)}\n'
        '${AppText.t(context, 'พื้นที่', 'Location')} ${provinceLabel(context, listing.province)} ${amphoeLabel(context, listing.amphoe, province: listing.province)}\n'
        '${AppText.t(context, 'ผู้ขาย', 'Seller')} ${listing.sellerName}\n'
        '${AppText.t(context, 'รหัสประกาศ', 'Listing ID')} ${listing.listingId}';
    await SharePlus.instance.share(ShareParams(text: message));
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _sellerDocStream(
    String sellerId,
  ) {
    return _firestore.collection('users').doc(sellerId).snapshots();
  }

  double _sellerRating(Map<String, dynamic>? data) {
    if (data == null) return 0;
    return (data['rating'] as num?)?.toDouble() ?? 0;
  }

  int _sellerRatingCount(Map<String, dynamic>? data) {
    if (data == null) return 0;
    return (data['ratingCount'] as num?)?.toInt() ?? 0;
  }

  DateTime? _sellerMemberSince(Map<String, dynamic>? data) {
    if (data == null) return null;
    final dynamic raw = data['createdAt'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ListingModel?>(
      stream: _listingService.watchListingById(widget.listingId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: AppColors.white,
              title: BrandedAppBarTitle(
                AppText.t(context, 'รายละเอียดประกาศ', 'Listing Detail'),
              ),
              actions: const <Widget>[
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: LanguageMenuButton(iconColor: AppColors.white),
                ),
              ],
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final ListingModel? listing = snapshot.data;
        if (listing == null) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: AppColors.white,
              title: BrandedAppBarTitle(
                AppText.t(context, 'รายละเอียดประกาศ', 'Listing Detail'),
              ),
              actions: const <Widget>[
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: LanguageMenuButton(iconColor: AppColors.white),
                ),
              ],
            ),
            body: Center(
              child: Text(
                AppText.t(context, 'ไม่พบประกาศนี้', 'Listing not found.'),
              ),
            ),
          );
        }

        final bool hasImages = listing.images.isNotEmpty;
        final Color statusColor = _statusColor(listing);

        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: AppColors.white,
            title: BrandedAppBarTitle(
              AppText.t(context, 'รายละเอียดประกาศ', 'Listing Detail'),
            ),
            actions: <Widget>[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: LanguageMenuButton(iconColor: AppColors.white),
              ),
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: AppText.t(context, 'แชร์ประกาศ', 'Share Listing'),
                onPressed: () => _shareListing(listing),
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                  height: 280,
                  child: hasImages
                      ? Stack(
                          children: <Widget>[
                            CarouselSlider.builder(
                              itemCount: listing.images.length,
                              itemBuilder: (context, index, realIndex) {
                                final imageUrl = listing.images[index];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.network(
                                      imageUrl,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      errorBuilder: (_, _, _) => Container(
                                        color: Colors.grey.shade300,
                                        alignment: Alignment.center,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                          size: 44,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                              options: CarouselOptions(
                                height: 280,
                                viewportFraction: listing.images.length > 1
                                    ? 0.92
                                    : 1.0,
                                enlargeCenterPage: listing.images.length > 1,
                                enlargeStrategy:
                                    CenterPageEnlargeStrategy.height,
                                enableInfiniteScroll:
                                    listing.images.length > 1,
                                autoPlay: false,
                                onPageChanged: (index, _) {
                                  _carouselImageIndex.value = index;
                                },
                              ),
                            ),
                            Positioned(
                              bottom: 10,
                              left: 0,
                              right: 0,
                              child: ValueListenableBuilder<int>(
                                valueListenable: _carouselImageIndex,
                                builder: (context, int current, _) {
                                  return Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: List<Widget>.generate(
                                      listing.images.length,
                                      (index) => Container(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        width: current == index ? 16 : 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: current == index
                                              ? Colors.white
                                              : Colors.white70,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        )
                      : Container(
                          color: Colors.grey.shade300,
                          alignment: Alignment.center,
                          child: const Icon(Icons.image_outlined, size: 56),
                        ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryTint12,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  _categoryIcon(listing.category),
                                  size: 16,
                                  color: AppColors.primaryGreen,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  listing.category.isEmpty
                                      ? AppText.t(
                                          context,
                                          'ไม่ระบุหมวดหมู่',
                                          'Uncategorized',
                                        )
                                      : categoryLabel(
                                          context,
                                          listing.category,
                                        ),
                                  style: const TextStyle(
                                    color: AppColors.primaryGreen,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (listing.subCategory.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                subCategoryLabel(context, listing.subCategory),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _statusText(listing),
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        listing.title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '฿${listing.price.toStringAsFixed(0)} · ${priceUnitLabel(context, listing.priceUnit)}',
                        style: const TextStyle(
                          fontSize: 22,
                          color: AppColors.primaryGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppText.t(
                          context,
                          'จำนวน ${listing.quantity} ${listing.quantityUnit}',
                          'Quantity ${listing.quantity} ${quantityUnitLabel(context, listing.quantityUnit)}',
                        ),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.location_pin,
                            color: AppColors.primaryGreen,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: LocalizedLocationSummary(
                              province: listing.province,
                              amphoe: listing.amphoe,
                              useDashForEmptyParts: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: _sellerDocStream(listing.sellerId),
                        builder: (context, sellerSnapshot) {
                          final Map<String, dynamic>? sellerData =
                              sellerSnapshot.data?.data();
                          final double rating = _sellerRating(sellerData);
                          final int ratingCount = _sellerRatingCount(
                            sellerData,
                          );
                          final DateTime? memberSince =
                              _sellerMemberSince(sellerData) ??
                              listing.createdAt;
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.primaryTint06,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  AppText.t(
                                    context,
                                    'ผู้ขาย: ${listing.sellerName.isEmpty ? '-' : listing.sellerName}',
                                    'Seller: ${listing.sellerName.isEmpty ? '-' : listing.sellerName}',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppText.t(
                                    context,
                                    'สมาชิกตั้งแต่ ${_formatDate(memberSince)}',
                                    'Member since ${_formatDate(memberSince)}',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: <Widget>[
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 18,
                                      color: Colors.amber,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      ratingCount > 0
                                          ? '${rating.toStringAsFixed(1)} (${AppText.t(context, '$ratingCount รีวิว', '$ratingCount reviews')})'
                                          : '${rating.toStringAsFixed(1)} (${AppText.t(context, 'ยังไม่มีรีวิว', 'No reviews yet')})',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      Text(
                        AppText.t(context, 'รายละเอียด', 'Description'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        listing.description.isEmpty
                            ? AppText.t(
                                context,
                                'ผู้ขายไม่ได้ระบุรายละเอียดเพิ่มเติม',
                                'Seller did not provide additional details.',
                              )
                            : listing.description,
                        style: const TextStyle(height: 1.45),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppText.t(
                          context,
                          'รหัสประกาศ: ${listing.listingId}',
                          'Listing ID: ${listing.listingId}',
                        ),
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: () => _openContact(listing),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        icon: const Icon(Icons.chat_outlined),
                        label: Text(
                          AppText.t(context, 'ติดต่อผู้ขาย', 'Contact Seller'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => _callSeller(listing),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: AppColors.primaryGreen,
                          side: const BorderSide(color: AppColors.primaryGreen),
                        ),
                        icon: const Icon(Icons.phone_outlined),
                        label: Text(
                          AppText.t(context, 'โทรหาผู้ขาย', 'Call Seller'),
                        ),
                      ),
                    ],
                  ),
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
