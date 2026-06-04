import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/listing_categories.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/offer_model.dart';
import '../models/transaction_model.dart';
import '../services/listing_service.dart';
import '../services/transaction_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/async_buyer_summary.dart';
import '../widgets/async_listing_title.dart';
import '../widgets/language_menu_button.dart';
import '../widgets/listing_localized_text.dart';
import 'conversations_inbox_screen.dart';
import 'transaction_detail_screen.dart';

class MyMarketScreen extends StatefulWidget {
  const MyMarketScreen({super.key});

  @override
  State<MyMarketScreen> createState() => _MyMarketScreenState();
}

class _MyMarketScreenState extends State<MyMarketScreen>
    with SingleTickerProviderStateMixin {
  final ListingService _listingService = ListingService();
  final TransactionService _transactionService = TransactionService();
  late final TabController _tabController;

  int _sellingTopIndex = 0; // 0 listings, 1 history
  int _sellingFilterIndex = 0; // 0 active, 1 sold, 2 expired, 3 all
  int _buyingTopIndex = 0; // 0 offers, 1 history

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool _isExpired(ListingModel listing) {
    final DateTime? expires = listing.expiresAt;
    if (expires == null) return false;
    return expires.isBefore(DateTime.now());
  }

  List<ListingModel> _filterSelling(List<ListingModel> all) {
    switch (_sellingFilterIndex) {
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
      case 3:
      default:
        return all;
    }
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primaryTint12,
      labelStyle: TextStyle(
        color: selected ? AppColors.primaryGreen : Colors.grey.shade800,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      side: BorderSide(color: Colors.grey.shade200),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _sellingTab(String uid) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _chip(
                label: AppText.t(context, 'ประกาศ', 'Listings'),
                selected: _sellingTopIndex == 0,
                onTap: () => setState(() => _sellingTopIndex = 0),
              ),
              _chip(
                label: AppText.t(context, 'ประวัติ', 'History'),
                selected: _sellingTopIndex == 1,
                onTap: () => setState(() => _sellingTopIndex = 1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _sellingTopIndex == 1
              ? _sellingHistory(uid)
              : _sellingListings(uid),
        ),
      ],
    );
  }

  Widget _sellingHistory(String uid) {
    return StreamBuilder<List<TransactionModel>>(
      stream: _transactionService.watchMyTransactionsAsSeller(uid),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                AppText.t(
                  context,
                  'โหลดประวัติไม่สำเร็จ',
                  'Could not load history.',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final List<TransactionModel> txs =
            snap.data ?? const <TransactionModel>[];
        if (txs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                AppText.t(context, 'ยังไม่มีประวัติการขาย', 'No sales yet.'),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: txs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final TransactionModel tx = txs[i];
            final String status = tx.status;
            return Card(
              elevation: 0.8,
              child: ListTile(
                leading: const Icon(
                  Icons.verified_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: Text(
                  AppText.t(
                    context,
                    '฿${tx.agreedAmount.toStringAsFixed(0)} · $status',
                    '฿${tx.agreedAmount.toStringAsFixed(0)} · $status',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: AsyncListingTitle(listingId: tx.listingId, maxLines: 2),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TransactionDetailScreen(
                        transactionId: tx.transactionId,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _sellingListings(String uid) {
    return StreamBuilder<List<ListingModel>>(
      stream: _listingService.getMyListings(uid),
      builder: (context, listingSnap) {
        final List<ListingModel> all = listingSnap.data ?? const <ListingModel>[];
        final List<ListingModel> filtered = _filterSelling(all);

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collectionGroup('offers')
              .where('sellerId', isEqualTo: uid)
              .limit(400)
              .snapshots(),
          builder: (context, offerSnap) {
            final List<OfferModel> offers = (offerSnap.data?.docs ?? const [])
                .whereType<QueryDocumentSnapshot<Map<String, dynamic>>>()
                .map(OfferModel.fromCollectionGroupDocument)
                .where((o) => o.listingId.isNotEmpty)
                .toList();

            final Map<String, List<OfferModel>> byListing =
                <String, List<OfferModel>>{};
            for (final OfferModel o in offers) {
              byListing.putIfAbsent(o.listingId, () => <OfferModel>[]).add(o);
            }
            for (final entry in byListing.entries) {
              entry.value.sort(OfferModel.compareNewestFirst);
            }

            return CustomScrollView(
              slivers: <Widget>[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _chip(
                          label: AppText.t(context, 'กำลังขาย', 'Active'),
                          selected: _sellingFilterIndex == 0,
                          onTap: () => setState(() => _sellingFilterIndex = 0),
                        ),
                        _chip(
                          label: AppText.t(context, 'ขายแล้ว', 'Sold'),
                          selected: _sellingFilterIndex == 1,
                          onTap: () => setState(() => _sellingFilterIndex = 1),
                        ),
                        _chip(
                          label: AppText.t(context, 'หมดอายุ', 'Expired'),
                          selected: _sellingFilterIndex == 2,
                          onTap: () => setState(() => _sellingFilterIndex = 2),
                        ),
                        _chip(
                          label: AppText.t(context, 'ทั้งหมด', 'All'),
                          selected: _sellingFilterIndex == 3,
                          onTap: () => setState(() => _sellingFilterIndex = 3),
                        ),
                      ],
                    ),
                  ),
                ),
                if (filtered.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          AppText.t(
                            context,
                            'ยังไม่มีรายการ',
                            'No items yet.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else
                  SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final ListingModel l = filtered[i];
                      final bool negotiable = isNegotiablePriceUnit(l.priceUnit);
                      final List<OfferModel> list =
                          byListing[l.listingId] ?? const <OfferModel>[];
                      final int pending = list.where((o) => o.sellerCanRespond).length;
                      final OfferModel? latest =
                          list.isNotEmpty ? list.first : null;

                      // Fixed-price listings use the same `offers` docs for "buy at
                      // listed price" requests, but [isNegotiablePriceUnit] is false.
                      // Listing detail always shows buyer offers to the seller; mirror
                      // that here whenever there are offers, or when negotiable (empty
                      // state: "No offers yet").
                      final bool showOfferChip = negotiable || list.isNotEmpty;
                      final String badge = !showOfferChip
                          ? ''
                          : pending > 0
                              ? AppText.t(
                                  context,
                                  'มีข้อเสนอใหม่ $pending',
                                  '$pending new offers',
                                )
                              : (latest != null
                                  ? AppText.t(
                                      context,
                                      'ข้อเสนอล่าสุด ฿${latest.amount.toStringAsFixed(0)}',
                                      'Latest offer ฿${latest.amount.toStringAsFixed(0)}',
                                    )
                                  : AppText.t(
                                      context,
                                      'ยังไม่มีข้อเสนอ',
                                      'No offers yet',
                                    ));

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Card(
                          elevation: 0.8,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.of(context).pushNamed(
                                '/listing-detail',
                                arguments: <String, dynamic>{
                                  'listingId': l.listingId,
                                },
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  ListingLocalizedTitleText(
                                    listing: l,
                                    maxLines: 2,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: <Widget>[
                                      Chip(
                                        label: Text(l.status),
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      if (showOfferChip)
                                        Chip(
                                          label: Text(badge),
                                          backgroundColor: pending > 0
                                              ? Colors.orange.shade50
                                              : Colors.grey.shade100,
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buyingTab(String uid) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _chip(
                label: AppText.t(context, 'ข้อเสนอ', 'Offers'),
                selected: _buyingTopIndex == 0,
                onTap: () => setState(() => _buyingTopIndex = 0),
              ),
              _chip(
                label: AppText.t(context, 'ประวัติ', 'History'),
                selected: _buyingTopIndex == 1,
                onTap: () => setState(() => _buyingTopIndex = 1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _buyingTopIndex == 1
              ? _buyingHistory(uid)
              : _buyingOffers(uid),
        ),
      ],
    );
  }

  Widget _buyingHistory(String uid) {
    return StreamBuilder<List<TransactionModel>>(
      stream: _transactionService.watchMyTransactionsAsBuyer(uid),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                AppText.t(
                  context,
                  'โหลดประวัติไม่สำเร็จ',
                  'Could not load history.',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final List<TransactionModel> txs =
            snap.data ?? const <TransactionModel>[];
        if (txs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                AppText.t(context, 'ยังไม่มีประวัติการซื้อ', 'No purchases yet.'),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: txs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final TransactionModel tx = txs[i];
            final String status = tx.status;
            return Card(
              elevation: 0.8,
              child: ListTile(
                leading: const Icon(
                  Icons.shopping_bag_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: Text(
                  AppText.t(
                    context,
                    '฿${tx.agreedAmount.toStringAsFixed(0)} · $status',
                    '฿${tx.agreedAmount.toStringAsFixed(0)} · $status',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: AsyncListingTitle(listingId: tx.listingId, maxLines: 2),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TransactionDetailScreen(
                        transactionId: tx.transactionId,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buyingOffers(String uid) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collectionGroup('offers')
          .where('buyerId', isEqualTo: uid)
          .limit(250)
          .snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                AppText.t(
                  context,
                  'โหลดข้อเสนอไม่สำเร็จหรือไม่มีสิทธิ์',
                  'Could not load offers or access was denied.',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data?.docs ?? const [];
        final List<OfferModel> flat = docs
            .whereType<QueryDocumentSnapshot<Map<String, dynamic>>>()
            .map(OfferModel.fromCollectionGroupDocument)
            .where((OfferModel o) => o.listingId.isNotEmpty)
            .toList();
        flat.sort(OfferModel.compareNewestFirst);
        final List<OfferModel> offers =
            OfferModel.dedupeLatestPerListingAndBuyer(flat);

        if (offers.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                AppText.t(context, 'ยังไม่มีข้อเสนอ', 'No offers yet.'),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        String statusLabel(OfferModel o) {
          if (o.displayAsExpired) {
            return AppText.t(context, 'หมดอายุ', 'Expired');
          }
          switch (o.status) {
            case 'pending':
              return AppText.t(context, 'รอตอบรับ', 'Pending');
            case 'accepted':
              return AppText.t(context, 'ยอมรับแล้ว', 'Accepted');
            case 'declined':
              return AppText.t(context, 'ปฏิเสธ', 'Declined');
            case 'cancelled':
              return AppText.t(context, 'ยกเลิก', 'Cancelled');
            case 'expired':
              return AppText.t(context, 'หมดอายุ', 'Expired');
            default:
              return o.status;
          }
        }

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: offers.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final OfferModel o = offers[i];
            return Card(
              elevation: 0.8,
              child: ListTile(
                isThreeLine: true,
                leading: const Icon(
                  Icons.local_offer_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: Text(
                  '฿${o.amount.toStringAsFixed(0)} · ${statusLabel(o)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AsyncListingTitle(
                      listingId: o.listingId,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AsyncBuyerSummary(
                      buyerId: o.sellerId,
                      roleLabelThai: 'ผู้ขาย',
                      roleLabelEnglish: 'Seller',
                    ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).pushNamed(
                    '/listing-detail',
                    arguments: <String, dynamic>{'listingId': o.listingId},
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(AppText.t(context, 'ตลาดของฉัน', 'My Market')),
        actions: <Widget>[
          if (user != null)
            IconButton(
              tooltip: AppText.t(context, 'แชท', 'Chats'),
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ConversationsInboxScreen(),
                  ),
                );
              },
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.white,
          labelColor: AppColors.white,
          unselectedLabelColor: Colors.white70,
          tabs: <Widget>[
            Tab(text: AppText.t(context, 'ขาย', 'Selling')),
            Tab(text: AppText.t(context, 'ซื้อ', 'Buying')),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: user == null
            ? Center(child: Text(AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.')))
            : TabBarView(
                controller: _tabController,
                children: <Widget>[
                  _sellingTab(user.uid),
                  _buyingTab(user.uid),
                ],
              ),
      ),
    );
  }
}

