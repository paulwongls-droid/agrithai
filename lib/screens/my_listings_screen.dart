import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/listing_service.dart';
import '../services/transaction_service.dart';
import '../widgets/agrithai_brand.dart';
import '../utils/listing_price_display.dart';
import '../widgets/language_menu_button.dart';
import '../widgets/listing_localized_text.dart';
import 'create_listing_screen.dart';
import 'listing_detail_screen.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key, required this.sellerId});

  final String sellerId;

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen>
    with SingleTickerProviderStateMixin {
  final ListingService _listingService = ListingService();
  final AuthService _authService = AuthService();
  final TransactionService _transactionService = TransactionService();
  late final TabController _tabController;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadCurrentUser();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUser() async {
    final user = await _authService.getCurrentUser();
    if (!mounted) return;
    setState(() => _currentUser = user);
  }

  /// Calendar-day countdown until [expiresAt] in active locale.
  String _expiryCountdown(DateTime? expiresAt) {
    if (expiresAt == null) {
      return AppText.t(context, 'ไม่ระบุวันหมดอายุ', 'No expiry date');
    }
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime endDay = DateTime(
      expiresAt.year,
      expiresAt.month,
      expiresAt.day,
    );
    final int days = endDay.difference(today).inDays;
    if (days < 0) return AppText.t(context, 'หมดอายุแล้ว', 'Expired');
    if (days == 0) {
      if (expiresAt.isBefore(now)) {
        return AppText.t(context, 'หมดอายุแล้ว', 'Expired');
      }
      return AppText.t(context, 'หมดอายุวันนี้', 'Expires today');
    }
    return AppText.t(context, 'เหลือ $days วัน', '$days days left');
  }

  Future<void> _openEditListing(ListingModel listing) async {
    final user = _currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'ไม่พบข้อมูลผู้ใช้งาน',
              'User profile not found.',
            ),
          ),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CreateListingScreen(),
        settings: RouteSettings(
          arguments: <String, dynamic>{'user': user, 'listing': listing},
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(ListingModel listing) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(AppText.t(context, 'ลบประกาศ', 'Remove Listing')),
          content: Text(
            AppText.t(
              context,
              'ต้องการลบ "${listing.title}" ใช่หรือไม่?',
              'Remove "${listing.title}"?',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppText.t(context, 'ยกเลิก', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: Text(AppText.t(context, 'ลบ', 'Delete')),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _deleteListing(ListingModel listing) async {
    final result = await _listingService.deleteListing(listing.listingId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == null
              ? AppText.t(
                  context,
                  'ลบประกาศไม่สำเร็จ',
                  'Failed to delete listing.',
                )
              : AppText.t(context, 'ลบประกาศแล้ว', 'Listing deleted.'),
        ),
      ),
    );
  }

  Future<void> _markAsSold(ListingModel listing) async {
    if (listing.status == 'sold') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'ประกาศนี้ถูกทำเครื่องหมายว่าขายแล้ว',
              'This listing is already marked as sold.',
            ),
          ),
        ),
      );
      return;
    }

    final result = await _listingService.updateListing(
      listing.copyWith(status: 'sold', soldAt: DateTime.now()),
    );
    if (result == true) {
      final String sellerId = listing.sellerId.trim();
      if (sellerId.isNotEmpty) {
        try {
          final existing = await _transactionService
              .fetchMyTransactionForListing(
                listingId: listing.listingId,
                userId: sellerId,
              );
          if (existing == null) {
            await _transactionService.createManualSaleTransaction(
              listingId: listing.listingId,
              sellerId: sellerId,
              agreedAmount: listing.price,
            );
          }
        } catch (_) {
          // Best-effort: listing marked sold; transaction history may be missing.
        }
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == null
              ? AppText.t(
                  context,
                  'เปลี่ยนสถานะไม่สำเร็จ',
                  'Failed to update status.',
                )
              : AppText.t(context, 'บันทึกเป็นขายแล้ว', 'Marked as sold.'),
        ),
      ),
    );
  }

  bool _isExpired(ListingModel listing) {
    final DateTime? expires = listing.expiresAt;
    if (expires == null) return false;
    return expires.isBefore(DateTime.now());
  }

  /// Shared shape, padding, and outline weight for Edit / Mark as Sold / Remove.
  ButtonStyle _listingCardOutlineButtonStyle({
    required Color foreground,
    required Color border,
  }) {
    return OutlinedButton.styleFrom(
      foregroundColor: foreground,
      side: BorderSide(color: border, width: 1),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      minimumSize: const Size(0, 40),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  List<ListingModel> _filterByTab(List<ListingModel> all, int tabIndex) {
    switch (tabIndex) {
      case 0:
        return all
            .where((l) => l.status == 'active' && !_isExpired(l))
            .toList(growable: false);
      case 1:
        return all.where((l) => l.status == 'sold').toList(growable: false);
      case 2:
        return all
            .where((l) => _isExpired(l) && l.status != 'sold')
            .toList(growable: false);
      default:
        return all;
    }
  }

  Widget _emptyState() {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.primaryTint06,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.storefront_outlined,
              size: 42,
              color: AppColors.black54,
            ),
            const SizedBox(height: 10),
            Text(
              AppText.t(
                context,
                'ยังไม่มีประกาศในหมวดนี้',
                'No listings in this tab yet.',
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppText.t(
                context,
                'อัปโหลดสินค้าเพื่อค้นหาผู้ซื้อ',
                'Upload Product to find sellers',
              ),
              style: const TextStyle(color: AppColors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListingCard(ListingModel listing) {
    final String st = listing.status.trim();
    final bool showMarkSold =
        (st == 'active' || st.isEmpty) && st != 'sold' && st != 'inactive';
    return Card(
      elevation: 1.2,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ListingDetailScreen(listingId: listing.listingId),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 120,
                height: 82,
                child: listing.images.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CarouselSlider.builder(
                          itemCount: listing.images.length,
                          itemBuilder: (context, imageIndex, _) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(
                                  listing.images[imageIndex],
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  errorBuilder: (_, _, _) => Container(
                                    color: Colors.grey.shade200,
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.image_not_supported_outlined,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                          options: CarouselOptions(
                            height: 82,
                            viewportFraction: listing.images.length > 1
                                ? 0.92
                                : 1.0,
                            enableInfiniteScroll: listing.images.length > 1,
                            autoPlay: false,
                            enlargeCenterPage: listing.images.length > 1,
                            enlargeStrategy: CenterPageEnlargeStrategy.height,
                          ),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(Icons.image_outlined),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ListingLocalizedTitleText(
                      listing: listing,
                      maxLines: 1,
                      style: AppTextStyles.cardTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      listingPriceDisplaySubtitle(context, listing),
                      style: AppTextStyles.priceEmphasis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppText.t(
                        context,
                        'ยอดเข้าชม ${listing.viewCount} ครั้ง',
                        '${listing.viewCount} views',
                      ),
                      style: AppTextStyles.listingMeta,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _expiryCountdown(listing.expiresAt),
                      style: AppTextStyles.listingCaption.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        OutlinedButton(
                          onPressed: () => _openEditListing(listing),
                          style: _listingCardOutlineButtonStyle(
                            foreground: AppColors.primaryGreen,
                            border: AppColors.primaryGreen,
                          ),
                          child: Text(
                            AppText.t(context, 'แก้ไขประกาศ', 'Edit Listing'),
                          ),
                        ),
                        if (showMarkSold)
                          OutlinedButton(
                            onPressed: () => _markAsSold(listing),
                            style: _listingCardOutlineButtonStyle(
                              foreground: AppColors.primaryGreen,
                              border: AppColors.primaryGreen,
                            ),
                            child: Text(
                              AppText.t(
                                context,
                                'ทำเครื่องหมายว่าขายแล้ว',
                                'Mark as Sold',
                              ),
                            ),
                          ),
                        OutlinedButton(
                          onPressed: () async {
                            if (await _confirmDelete(listing)) {
                              await _deleteListing(listing);
                            }
                          },
                          style: _listingCardOutlineButtonStyle(
                            foreground: Colors.red.shade700,
                            border: Colors.red.shade300,
                          ),
                          child: Text(
                            AppText.t(context, 'ลบประกาศ', 'Remove Listing'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onRefresh() async {
    await _loadCurrentUser();
    if (!mounted) return;
    setState(() {});
  }

  Widget _buildTabContent(List<ListingModel> filtered) {
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: filtered.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: <Widget>[const SizedBox(height: 90), _emptyState()],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) => _buildListingCard(filtered[index]),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ListingModel>>(
      stream: _listingService.getMyListings(widget.sellerId),
      builder: (context, snapshot) {
        final listings = snapshot.data ?? const <ListingModel>[];
        final activeCount = _filterByTab(listings, 0).length;
        final soldCount = _filterByTab(listings, 1).length;
        final expiredCount = _filterByTab(listings, 2).length;

        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: AppColors.white,
            title: BrandedAppBarTitle(
              AppText.t(context, 'ประกาศของฉัน', 'My Listings'),
            ),
            actions: const <Widget>[
              Padding(
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: LanguageMenuButton(iconColor: AppColors.white),
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              tabs: <Tab>[
                Tab(
                  text:
                      '${AppText.t(context, 'ใช้งาน', 'Active')} ($activeCount)',
                ),
                Tab(
                  text: '${AppText.t(context, 'ขายแล้ว', 'Sold')} ($soldCount)',
                ),
                Tab(
                  text:
                      '${AppText.t(context, 'หมดอายุ', 'Expired')} ($expiredCount)',
                ),
              ],
            ),
          ),
          body: SafeArea(
            top: false,
            child: snapshot.connectionState == ConnectionState.waiting
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: <Widget>[
                      _buildTabContent(_filterByTab(listings, 0)),
                      _buildTabContent(_filterByTab(listings, 1)),
                      _buildTabContent(_filterByTab(listings, 2)),
                    ],
                  ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final user = _currentUser;
              if (user == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppText.t(
                        context,
                        'ไม่พบข้อมูลผู้ใช้งาน',
                        'User profile not found.',
                      ),
                    ),
                  ),
                );
                return;
              }
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CreateListingScreen(),
                  settings: RouteSettings(arguments: user),
                ),
              );
            },
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: AppColors.white,
            icon: const Icon(Icons.add),
            label: Text(AppText.t(context, 'ลงประกาศ', 'Create Listing')),
          ),
        );
      },
    );
  }
}
