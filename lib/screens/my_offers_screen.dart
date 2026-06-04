import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../models/offer_model.dart';
import '../services/offer_service.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/async_listing_title.dart';
import '../widgets/language_menu_button.dart';

class MyOffersScreen extends StatefulWidget {
  const MyOffersScreen({super.key});

  @override
  State<MyOffersScreen> createState() => _MyOffersScreenState();
}

class _MyOffersScreenState extends State<MyOffersScreen> {
  final OfferService _offerService = OfferService();
  final Set<String> _cancelling = <String>{};

  String _statusLabel(BuildContext context, OfferModel o) {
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

  Future<void> _cancelOffer(OfferModel o) async {
    final String key = '${o.listingId}|${o.offerId}';
    if (_cancelling.contains(key)) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppText.t(ctx, 'ยกเลิกข้อเสนอ?', 'Cancel this offer?')),
        content: Text(
          AppText.t(
            ctx,
            'ผู้ขายจะไม่เห็นข้อเสนอนี้อีกต่อไป',
            'The seller will no longer see this offer.',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppText.t(ctx, 'ไม่', 'No')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppText.t(ctx, 'ยกเลิก', 'Cancel offer')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling.add(key));
    try {
      await _offerService.buyerCancel(
        listingId: o.listingId,
        offerId: o.offerId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.t(context, 'ยกเลิกข้อเสนอแล้ว', 'Offer cancelled.'),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.t(context, 'ยกเลิกไม่สำเร็จ', 'Could not cancel offer.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _cancelling.remove(key));
      }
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
          AppText.t(context, 'ข้อเสนอที่ส่ง', 'Offers you sent'),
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
                    .where('buyerId', isEqualTo: user.uid)
                    .limit(200)
                    .snapshots(),
                builder: (context, snap) {
                  if (snap.hasError) {
                    final Object? err = snap.error;
                    final FirebaseException? fe = err is FirebaseException
                        ? err
                        : null;
                    final String code = (fe?.code ?? '').toLowerCase();
                    final bool networkish =
                        code == 'unavailable' ||
                        (err?.toString().contains('UnknownHostException') ??
                            false) ||
                        (err?.toString().contains('Unable to resolve host') ??
                            false);
                    final String msg = networkish
                        ? AppText.t(
                            context,
                            'ไม่สามารถเชื่อมต่ออินเทอร์เน็ตได้ กรุณาตรวจสอบเครือข่ายแล้วลองใหม่',
                            'Network error. Check your internet connection and try again.',
                          )
                        : AppText.t(
                            context,
                            'โหลดข้อเสนอไม่สำเร็จหรือไม่มีสิทธิ์',
                            'Could not load offers or access was denied.',
                          );
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(msg, textAlign: TextAlign.center),
                      ),
                    );
                  }
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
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
                          AppText.t(
                            context,
                            'ยังไม่มีข้อเสนอ',
                            'No offers yet.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: offers.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final OfferModel o = offers[i];
                      final String key = '${o.listingId}|${o.offerId}';
                      final bool cancelling = _cancelling.contains(key);
                      final bool showCancel = o.status == 'pending';
                      return Card(
                        elevation: 0.8,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              ListTile(
                                isThreeLine: true,
                                leading: const Icon(
                                  Icons.local_offer_outlined,
                                  color: AppColors.primaryGreen,
                                ),
                                title: Text(
                                  '฿${o.amount.toStringAsFixed(0)} · ${_statusLabel(context, o)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    AsyncListingTitle(
                                      listingId: o.listingId,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade800,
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
                                        fontSize: 11,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () {
                                  Navigator.of(context).pushNamed(
                                    '/listing-detail',
                                    arguments: <String, dynamic>{
                                      'listingId': o.listingId,
                                    },
                                  );
                                },
                              ),
                              if (showCancel)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    8,
                                  ),
                                  child: OutlinedButton.icon(
                                    onPressed: cancelling
                                        ? null
                                        : () => _cancelOffer(o),
                                    icon: cancelling
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.close, size: 18),
                                    label: Text(
                                      AppText.t(
                                        context,
                                        'ยกเลิกข้อเสนอ',
                                        'Cancel offer',
                                      ),
                                    ),
                                  ),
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
