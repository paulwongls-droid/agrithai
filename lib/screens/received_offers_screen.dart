import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/offer_model.dart';
import '../services/listing_service.dart';
import '../services/offer_seller_actions.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/async_buyer_summary.dart';
import '../widgets/async_listing_title.dart';
import '../widgets/language_menu_button.dart';

class ReceivedOffersScreen extends StatefulWidget {
  const ReceivedOffersScreen({super.key});

  @override
  State<ReceivedOffersScreen> createState() => _ReceivedOffersScreenState();
}

class _ReceivedOffersScreenState extends State<ReceivedOffersScreen> {
  final OfferSellerActions _sellerActions = OfferSellerActions();
  final ListingService _listingService = ListingService();
  bool _busy = false;

  String _statusLabel(OfferModel o) {
    if (o.displayAsExpired) {
      return AppText.t(context, 'หมดอายุ', 'Expired');
    }
    return switch (o.status) {
      'pending' => AppText.t(context, 'รอตอบรับ', 'Pending'),
      'accepted' => AppText.t(context, 'ยอมรับแล้ว', 'Accepted'),
      'declined' => AppText.t(context, 'ปฏิเสธ', 'Declined'),
      'cancelled' => AppText.t(context, 'ยกเลิก', 'Cancelled'),
      'expired' => AppText.t(context, 'หมดอายุ', 'Expired'),
      _ => o.status,
    };
  }

  void _snack(String th, String en) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(AppText.t(context, th, en))));
  }

  Future<void> _accept(OfferModel offer) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ListingModel? listing = await _listingService.fetchListingById(
        offer.listingId,
      );
      if (!mounted) return;
      if (listing == null) {
        _snack('ไม่พบประกาศ', 'Listing not found.');
        return;
      }
      final User? u = FirebaseAuth.instance.currentUser;
      if (u == null || u.uid != listing.sellerId) {
        _snack('ไม่มีสิทธิ์', 'Not allowed.');
        return;
      }
      final String? err = await _sellerActions.acceptOffer(
        listing: listing,
        offer: offer,
      );
      if (!mounted) return;
      if (err == 'stale') {
        _snack('ข้อเสนอนี้หมดอายุแล้ว', 'This offer has expired.');
      } else if (err == 'tx_failed') {
        _snack('ยืนยันไม่สำเร็จ', 'Could not accept.');
      } else {
        _snack('รับข้อเสนอแล้ว', 'Offer accepted.');
      }
    } catch (_) {
      if (mounted) {
        _snack('ยืนยันไม่สำเร็จ', 'Could not accept.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline(OfferModel offer) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ListingModel? listing = await _listingService.fetchListingById(
        offer.listingId,
      );
      if (!mounted) return;
      if (listing == null) {
        _snack('ไม่พบประกาศ', 'Listing not found.');
        return;
      }
      final User? u = FirebaseAuth.instance.currentUser;
      if (u == null || u.uid != listing.sellerId) {
        _snack('ไม่มีสิทธิ์', 'Not allowed.');
        return;
      }
      final String? err = await _sellerActions.declineOffer(
        listing: listing,
        offer: offer,
      );
      if (!mounted) return;
      if (err == 'stale') {
        _snack('ข้อเสนอนี้หมดอายุแล้ว', 'This offer has expired.');
      } else {
        _snack('ปฏิเสธข้อเสนอแล้ว', 'Offer declined.');
      }
    } catch (_) {
      if (mounted) {
        _snack('ทำรายการไม่สำเร็จ', 'Action failed.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(
          AppText.t(context, 'ข้อเสนอที่ได้รับ', 'Offers you received'),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: user == null
            ? Center(
                child: Text(
                  AppText.t(context, 'กรุณาเข้าสู่ระบบ', 'Please sign in.'),
                ),
              )
            : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collectionGroup('offers')
                    .where('sellerId', isEqualTo: user.uid)
                    .limit(200)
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
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final List<OfferModel> flat = (snap.data?.docs ?? const [])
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
                          AppText.t(
                            context,
                            'ยังไม่มีข้อเสนอจากผู้ซื้อ',
                            'No buyer offers yet.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: offers.length,
                    separatorBuilder: (BuildContext context, int index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final OfferModel o = offers[i];
                      final bool canRespond = o.sellerCanRespond;
                      return Card(
                        elevation: 0.8,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '฿${o.amount.toStringAsFixed(0)} · ${_statusLabel(o)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AsyncListingTitle(
                                listingId: o.listingId,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade900,
                                ),
                                maxLines: 2,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppText.t(
                                  context,
                                  'รหัสประกาศ · ${o.listingId}',
                                  'Listing ID · ${o.listingId}',
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AsyncBuyerSummary(buyerId: o.buyerId),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: <Widget>[
                                  OutlinedButton(
                                    onPressed: () {
                                      Navigator.of(context).pushNamed(
                                        '/listing-detail',
                                        arguments: <String, dynamic>{
                                          'listingId': o.listingId,
                                        },
                                      );
                                    },
                                    child: Text(
                                      AppText.t(
                                        context,
                                        'ดูประกาศ',
                                        'View listing',
                                      ),
                                    ),
                                  ),
                                  if (canRespond) ...<Widget>[
                                    FilledButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _accept(o),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.primaryGreen,
                                        foregroundColor: AppColors.white,
                                      ),
                                      child: Text(
                                        AppText.t(context, 'รับ', 'Accept'),
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _decline(o),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.red.shade700,
                                        side: BorderSide(
                                          color: Colors.red.shade300,
                                        ),
                                      ),
                                      child: Text(
                                        AppText.t(context, 'ปฏิเสธ', 'Decline'),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}
