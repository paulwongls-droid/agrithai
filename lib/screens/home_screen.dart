import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../constants/listing_categories.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/listing_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/home_market_filter_sheet.dart';
import '../widgets/language_menu_button.dart';
import 'create_listing_screen.dart';
import 'listing_detail_screen.dart';
import 'my_listings_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final ListingService _listingService = ListingService();

  UserModel? _currentUser;
  /// Applied marketplace filters (Thai canonical keys). Empty = no filter.
  final Set<String> _appliedRegions = <String>{};
  final Set<String> _appliedCategories = <String>{};
  bool _isLoadingUser = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final user = await _authService.getCurrentUser();
    if (!mounted) return;
    setState(() {
      _currentUser = user;
      _isLoadingUser = false;
    });
  }

  Stream<List<ListingModel>> _listingStream() {
    return _listingService.getListings(
      categories: _appliedCategories.isEmpty
          ? null
          : _appliedCategories.toList(),
      regions: _appliedRegions.isEmpty ? null : _appliedRegions.toList(),
    );
  }

  String _regionFilterButtonLabel() {
    if (_appliedRegions.isEmpty) {
      return AppText.t(context, 'ภูมิภาคทั้งหมด', 'All regions');
    }
    return AppText.t(
      context,
      'ภูมิภาค (${_appliedRegions.length})',
      'Regions (${_appliedRegions.length})',
    );
  }

  String _categoryFilterButtonLabel() {
    if (_appliedCategories.isEmpty) {
      return AppText.t(context, 'ทุกหมวดหมู่', 'All categories');
    }
    return AppText.t(
      context,
      'หมวดหมู่ (${_appliedCategories.length})',
      'Categories (${_appliedCategories.length})',
    );
  }

  Future<void> _openCreateListing() async {
    final user = _currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'กรุณาสร้างโปรไฟล์ก่อน',
              'Please create your profile first.',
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
    if (!mounted) return;
    setState(() {});
  }

  String _formatPostedDate(DateTime? dateTime) {
    if (dateTime == null) return '-';
    final String locale = AppText.isThai(context) ? 'th' : 'en';
    return DateFormat('d MMM yyyy', locale).format(dateTime);
  }

  void _onBottomNavTapped(int index) {
    if (index == 0) return;

    if (index == 1) {
      final user = _currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.t(
                context,
                'กรุณาสร้างโปรไฟล์ก่อน',
                'Please create your profile first.',
              ),
            ),
          ),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MyListingsScreen(sellerId: user.uid),
        ),
      );
      return;
    }

    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  }

  Widget _buildListingCard(ListingModel listing) {
    final bool isSold = listing.status == 'sold';
    final ColorFilter soldImageFilter = const ColorFilter.matrix(<double>[
      0.2126, 0.7152, 0.0722, 0, 0,
      0.2126, 0.7152, 0.0722, 0, 0,
      0.2126, 0.7152, 0.0722, 0, 0,
      0, 0, 0, 1, 0,
    ]);
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ListingDetailScreen(listingId: listing.listingId),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  listing.images.isNotEmpty
                      ? CarouselSlider.builder(
                          itemCount: listing.images.length,
                          itemBuilder: (context, imageIndex, _) {
                            return ColorFiltered(
                              colorFilter: isSold
                                  ? soldImageFilter
                                  : const ColorFilter.mode(
                                      Colors.transparent,
                                      BlendMode.srcOver,
                                    ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    listing.images[imageIndex],
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: Colors.grey.shade200,
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.image_not_supported_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                          options: CarouselOptions(
                            height: double.infinity,
                            viewportFraction: listing.images.length > 1
                                ? 0.92
                                : 1.0,
                            enlargeCenterPage: listing.images.length > 1,
                            enlargeStrategy: CenterPageEnlargeStrategy.height,
                            enableInfiniteScroll: listing.images.length > 1,
                            autoPlay: false,
                          ),
                        )
                      : Container(
                          color: Colors.grey.shade200,
                          alignment: Alignment.center,
                          child: const Icon(Icons.image_outlined),
                        ),
                  if (isSold)
                    Container(
                      color: Colors.black54,
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          AppText.t(context, 'ขายแล้ว', 'SOLD'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    listing.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.listingCardTitle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '฿${listing.price.toStringAsFixed(0)} · ${priceUnitLabel(context, listing.priceUnit)}',
                    style: AppTextStyles.priceEmphasis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${provinceLabel(context, listing.province)} • ${listing.sellerName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.listingMeta,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppText.t(
                      context,
                      'ลงประกาศ ${_formatPostedDate(listing.createdAt)}',
                      'Posted ${_formatPostedDate(listing.createdAt)}',
                    ),
                    style: AppTextStyles.listingCaption,
                  ),
                ],
              ),
            ),
          ],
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
          AppText.t(context, 'AgriThai', 'AgriThai'),
        ),
        actions: <Widget>[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.search),
            tooltip: AppText.t(context, 'ค้นหา', 'Search'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateListing,
        icon: const Icon(Icons.add),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        label: Text(AppText.t(context, 'ลงประกาศ', 'Create Listing')),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (_isLoadingUser)
              const LinearProgressIndicator()
            else
              Text(
                _currentUser == null
                    ? AppText.t(context, 'ยินดีต้อนรับ', 'Welcome')
                    : '${AppText.t(context, 'สวัสดี', 'Hello')} ${_currentUser!.displayName}',
                style: AppTextStyles.sectionBody,
              ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final Set<String>? next =
                          await showHomeRegionFilterSheet(
                        context: context,
                        initialSelected: Set<String>.from(_appliedRegions),
                      );
                      if (next != null && mounted) {
                        setState(() {
                          _appliedRegions
                            ..clear()
                            ..addAll(next);
                        });
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryGreen,
                      side: const BorderSide(color: AppColors.primaryGreen),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 8,
                      ),
                    ),
                    child: Text(
                      _regionFilterButtonLabel(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final Set<String>? next =
                          await showHomeCategoryFilterSheet(
                        context: context,
                        initialSelected: Set<String>.from(_appliedCategories),
                      );
                      if (next != null && mounted) {
                        setState(() {
                          _appliedCategories
                            ..clear()
                            ..addAll(next);
                        });
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryGreen,
                      side: const BorderSide(color: AppColors.primaryGreen),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 8,
                      ),
                    ),
                    child: Text(
                      _categoryFilterButtonLabel(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: StreamBuilder<List<ListingModel>>(
                stream: _listingStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final listings = snapshot.data ?? const <ListingModel>[];
                  if (listings.isEmpty) {
                    return Center(
                      child: Text(
                        AppText.t(
                          context,
                          'ไม่พบประกาศในขณะนี้',
                          'No listings found right now.',
                        ),
                      ),
                    );
                  }

                  return GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.68,
                        ),
                    itemCount: listings.length,
                    itemBuilder: (context, index) {
                      return _buildListingCard(listings[index]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        selectedItemColor: AppColors.primaryGreen,
        onTap: _onBottomNavTapped,
        items: <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: AppText.t(context, 'หน้าหลัก', 'Home'),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            label: AppText.t(context, 'ประกาศของฉัน', 'My Listings'),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: AppText.t(context, 'โปรไฟล์', 'Profile'),
          ),
        ],
      ),
    );
  }
}
