import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../constants/category_visuals.dart';
import '../constants/listing_categories.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/listing_service.dart';
import '../widgets/category_icon.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/home_market_filter_sheet.dart';
import '../widgets/language_menu_button.dart';
import '../utils/listing_price_display.dart';
import 'create_listing_screen.dart';
import 'listing_detail_screen.dart';
import 'my_market_screen.dart';
import 'my_offers_screen.dart';
import 'profile_screen.dart';
import 'received_offers_screen.dart';
import 'saved_listings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final ListingService _listingService = ListingService();

  UserModel? _currentUser;
  /// Applied marketplace region filters (Thai keys). Empty = all regions.
  final Set<String> _appliedRegions = <String>{};
  /// Single category filter from icon row; null = all categories.
  String? _selectedCategoryKey;
  bool _isLoadingUser = true;
  /// Latest marketplace grid items (for in-memory search); updated each feed build.
  List<ListingModel> _latestFeedListings = const <ListingModel>[];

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
      categories:
          _selectedCategoryKey != null ? <String>[_selectedCategoryKey!] : null,
      regions: _appliedRegions.isEmpty ? null : _appliedRegions.toList(),
    );
  }

  String _regionChipCaption() {
    if (_appliedRegions.isEmpty) {
      return AppText.t(context, 'ทุกภูมิภาค', 'All regions');
    }
    return AppText.t(
      context,
      'ภูมิภาค (${_appliedRegions.length})',
      'Regions (${_appliedRegions.length})',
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
      final User? authUser = FirebaseAuth.instance.currentUser;
      if (authUser == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.t(
                context,
                'กรุณาเข้าสู่ระบบเพื่อดูรายการโปรด',
                'Please sign in to view saved listings.',
              ),
            ),
          ),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SavedListingsScreen(userId: authUser.uid),
        ),
      );
      return;
    }

    if (index == 2) {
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
          builder: (_) => const MyMarketScreen(),
        ),
      );
      return;
    }

    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  }

  Future<void> _openRegionSheet() async {
    final Set<String>? next = await showHomeRegionFilterSheet(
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
  }

  void _openOffersHub() {
    final User? authUser = FirebaseAuth.instance.currentUser;
    if (authUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppText.t(
              context,
              'กรุณาเข้าสู่ระบบเพื่อดูข้อเสนอ',
              'Please sign in to view offers.',
            ),
          ),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(
                  Icons.send_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: Text(
                  AppText.t(ctx, 'ข้อเสนอที่ส่ง', 'Offers you sent'),
                ),
                subtitle: Text(
                  AppText.t(
                    ctx,
                    'ดูหรือยกเลิกข้อเสนอ',
                    'View or cancel your offers.',
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MyOffersScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.inbox_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: Text(
                  AppText.t(ctx, 'ข้อเสนอที่ได้รับ', 'Offers you received'),
                ),
                subtitle: Text(
                  AppText.t(
                    ctx,
                    'จัดการข้อเสนอบนประกาศของคุณ',
                    'Manage offers on your listings.',
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ReceivedOffersScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _onCategoryTapped(String categoryKey) {
    setState(() {
      if (_selectedCategoryKey == categoryKey) {
        _selectedCategoryKey = null;
      } else {
        _selectedCategoryKey = categoryKey;
      }
    });
  }

  void _openListingSearch() {
    showSearch<ListingModel?>(
      context: context,
      delegate: _HomeListingSearchDelegate(
        listings: List<ListingModel>.from(_latestFeedListings),
        labelsContext: context,
      ),
    );
  }

  Widget _buildExploreBar() {
    return SizedBox(
      height: 100,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _openRegionSheet,
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 58,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[
                    Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primaryGreen.withValues(alpha: 0.2),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.tune_rounded,
                            color: AppColors.primaryGreen,
                            size: 26,
                          ),
                        ),
                        if (_appliedRegions.isNotEmpty)
                          Positioned(
                            top: -2,
                            right: 2,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppColors.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _regionChipCaption(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.listingMeta.copyWith(
                        fontSize: 11,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 8),
              itemCount: listingMainCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (BuildContext context, int index) {
                final String key = listingMainCategories[index];
                final bool selected = _selectedCategoryKey == key;
                final Color accent = listingCategoryAccent(key);
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _onCategoryTapped(key),
                  child: SizedBox(
                    width: 78,
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(alpha: 0.18),
                            border: Border.all(
                              color: selected
                                  ? accent
                                  : accent.withValues(alpha: 0.25),
                              width: selected ? 2.2 : 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: CategoryIcon(
                            categoryKey: key,
                            size: 26,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          categoryLabel(context, key),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.listingMeta.copyWith(
                            fontSize: 11,
                            height: 1.15,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStrip() {
    return StreamBuilder<List<ListingModel>>(
      stream: _listingService.streamLatestGlobalHeroListings(visibleCap: 12),
      builder: (BuildContext context, AsyncSnapshot<List<ListingModel>> snapshot) {
        final List<ListingModel> heroList = snapshot.data ?? const <ListingModel>[];
        if (heroList.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: CarouselSlider.builder(
            itemCount: heroList.length,
            itemBuilder: (BuildContext context, int index, _) {
              final ListingModel listing = heroList[index];
              final bool isSold = listing.status == 'sold';
              final ColorFilter soldFilter = const ColorFilter.matrix(<double>[
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0, 0, 0, 1, 0,
              ]);
              return GestureDetector(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ListingDetailScreen(listingId: listing.listingId),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        listing.images.isNotEmpty
                            ? ColorFiltered(
                                colorFilter: isSold
                                    ? soldFilter
                                    : const ColorFilter.mode(
                                        Colors.transparent,
                                        BlendMode.srcOver,
                                      ),
                                child: Image.network(
                                  listing.images.first,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    color: Colors.grey.shade300,
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.image_not_supported_outlined,
                                      size: 40,
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                color: Colors.grey.shade300,
                                alignment: Alignment.center,
                                child: const Icon(Icons.image_outlined, size: 40),
                              ),
                        if (isSold)
                          Container(
                            color: AppColors.black54,
                            alignment: Alignment.center,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.black87,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                AppText.t(context, 'ขายแล้ว', 'SOLD'),
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
            options: CarouselOptions(
              height: 152,
              viewportFraction: 0.46,
              enlargeCenterPage: true,
              enlargeStrategy: CenterPageEnlargeStrategy.scale,
              padEnds: true,
              autoPlay: heroList.length > 1,
              autoPlayInterval: const Duration(seconds: 5),
            ),
          ),
        );
      },
    );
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
                      color: AppColors.black54,
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.black87,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          AppText.t(context, 'ขายแล้ว', 'SOLD'),
                          style: const TextStyle(
                            color: AppColors.white,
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
                    listingPriceDisplaySubtitle(context, listing),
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
            onPressed: _openOffersHub,
            icon: const Icon(Icons.local_offer_outlined),
            tooltip: AppText.t(context, 'ข้อเสนอ', 'Offers'),
          ),
          IconButton(
            onPressed: _openListingSearch,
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
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (_isLoadingUser)
            const LinearProgressIndicator()
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                _currentUser == null
                    ? AppText.t(context, 'ยินดีต้อนรับ', 'Welcome')
                    : '${AppText.t(context, 'สวัสดี', 'Hello')} ${_currentUser!.displayName}',
                style: AppTextStyles.sectionBody,
              ),
            ),
          Expanded(
            child: StreamBuilder<List<ListingModel>>(
              stream: _listingStream(),
              builder: (BuildContext context,
                  AsyncSnapshot<List<ListingModel>> snapshot,) {
                final bool waitingGrid =
                    snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData;
                final List<ListingModel> listings =
                    snapshot.data ?? const <ListingModel>[];
                if (snapshot.hasData) {
                  _latestFeedListings = listings;
                }

                return CustomScrollView(
                  slivers: <Widget>[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: _buildHeroStrip(),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: _buildExploreBar(),
                      ),
                    ),
                    if (waitingGrid)
                      const SliverFillRemaining(
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (listings.isEmpty)
                      SliverFillRemaining(
                        child: Center(
                          child: Text(
                            AppText.t(
                              context,
                              'ไม่พบประกาศในขณะนี้',
                              'No listings found right now.',
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 0.68,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (BuildContext context, int index) {
                              return _buildListingCard(listings[index]);
                            },
                            childCount: listings.length,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: 0,
        backgroundColor: AppColors.white,
        selectedItemColor: AppColors.primaryGreen,
        unselectedItemColor: AppColors.black54,
        onTap: _onBottomNavTapped,
        items: <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: AppText.t(context, 'หน้าหลัก', 'Home'),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite_outline),
            label: AppText.t(context, 'รายการโปรด', 'Saved'),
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

class _HomeListingSearchDelegate extends SearchDelegate<ListingModel?> {
  _HomeListingSearchDelegate({
    required List<ListingModel> listings,
    required BuildContext labelsContext,
  }) : _listings = listings,
       _labelsContext = labelsContext;

  final List<ListingModel> _listings;
  final BuildContext _labelsContext;

  List<ListingModel> _filtered(String q) {
    final String needle = q.trim().toLowerCase();
    if (needle.isEmpty) {
      return _listings;
    }
    bool has(String? s) => (s ?? '').toLowerCase().contains(needle);
    return _listings
        .where(
          (ListingModel l) =>
              has(l.title) ||
              has(l.description) ||
              has(l.sellerName) ||
              has(l.province) ||
              has(l.amphoe) ||
              has(l.subCategory) ||
              has(l.category),
        )
        .toList();
  }

  @override
  String? get searchFieldLabel =>
      AppText.t(_labelsContext, 'ค้นหาประกาศ', 'Search listings');

  @override
  ThemeData appBarTheme(BuildContext context) {
    final ThemeData base = Theme.of(context);
    return base.copyWith(
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        iconTheme: const IconThemeData(color: AppColors.white),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.white,
        selectionColor: Colors.white30,
        selectionHandleColor: AppColors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(
          color: AppColors.white.withValues(alpha: 0.85),
        ),
        border: InputBorder.none,
      ),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) {
    if (query.isEmpty) {
      return const <Widget>[];
    }
    return <Widget>[
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
          showSuggestions(context);
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildResultBody(context, query);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return _buildResultBody(context, query);
  }

  Widget _buildResultBody(BuildContext context, String q) {
    if (_listings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppText.t(
              _labelsContext,
              'ยังไม่มีประกาศในฟีดนี้',
              'No listings in the current feed yet.',
            ),
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionBody,
          ),
        ),
      );
    }

    final List<ListingModel> items = _filtered(q);
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppText.t(
              _labelsContext,
              'ไม่พบผลลัพธ์',
              'No matching listings',
            ),
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionBody,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (BuildContext context, int index) {
        final ListingModel listing = items[index];
        return ListTile(
          leading: SizedBox(
            width: 56,
            height: 56,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: listing.images.isNotEmpty
                  ? Image.network(
                      listing.images.first,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: Colors.grey.shade200,
                        alignment: Alignment.center,
                        child: const Icon(Icons.image_outlined),
                      ),
                    )
                  : Container(
                      color: Colors.grey.shade200,
                      alignment: Alignment.center,
                      child: const Icon(Icons.image_outlined),
                    ),
            ),
          ),
          title: Text(
            listing.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.listingCardTitle,
          ),
          subtitle: Text(
            '${listingPriceDisplaySubtitle(_labelsContext, listing)} · ${provinceLabel(_labelsContext, listing.province)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.listingMeta,
          ),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ListingDetailScreen(listingId: listing.listingId),
              ),
            );
            close(context, listing);
          },
        );
      },
    );
  }
}
