import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_colors.dart';
import '../constants/feature_flags.dart';
import '../constants/category_visuals.dart';
import '../constants/listing_categories.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../models/offer_model.dart';
import '../services/conversation_service.dart';
import '../services/listing_like_service.dart';
import '../services/listing_service.dart';
import '../services/offer_seller_actions.dart';
import '../services/offer_create_result.dart';
import '../services/offer_service.dart';
import '../services/transaction_service.dart';
import '../services/admin_claim_service.dart';
import '../services/admin_user_management_service.dart';
import 'create_listing_screen.dart';
import 'conversation_thread_screen.dart';
import 'transaction_detail_screen.dart';
import '../widgets/async_buyer_summary.dart';
import '../widgets/category_icon.dart';
import '../widgets/agrithai_brand.dart';
import '../widgets/language_menu_button.dart';
import '../widgets/listing_localized_text.dart';
import '../widgets/localized_location_widgets.dart';
import '../utils/listing_price_display.dart';
import '../utils/listing_share.dart';
import '../utils/thai_phone.dart';

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({super.key, required this.listingId});

  final String listingId;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  final ListingService _listingService = ListingService();
  final ListingLikeService _likeService = ListingLikeService();
  final OfferService _offerService = OfferService();
  final OfferSellerActions _offerSellerActions = OfferSellerActions();
  final ConversationService _conversationService = ConversationService();
  final TransactionService _transactionService = TransactionService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AdminClaimService _adminClaimService = AdminClaimService();
  final AdminUserManagementService _adminUserManagementService =
      AdminUserManagementService();

  /// Carousel page for dots only — must not call [setState] here: parent
  /// rebuild runs [CarouselSlider.didUpdateWidget], which recreates [PageController]
  /// and breaks horizontal swipes.
  final ValueNotifier<int> _carouselImageIndex = ValueNotifier<int>(0);
  final TextEditingController _offerComposer = TextEditingController();
  bool _submittingOffer = false;
  bool _respondingOffer = false;
  bool _checkingAdmin = false;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _listingService.incrementViewCount(widget.listingId);
    _resolveAdmin();
  }

  Future<void> _resolveAdmin() async {
    if (_checkingAdmin) return;
    _checkingAdmin = true;
    try {
      final bool admin = await _adminClaimService.userIsSupportAdmin();
      if (mounted) setState(() => _isAdmin = admin);
    } catch (_) {
      if (mounted) setState(() => _isAdmin = false);
    } finally {
      _checkingAdmin = false;
    }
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
    _offerComposer.dispose();
    super.dispose();
  }

  String _formatDate(DateTime? dateTime) {
    if (dateTime == null) return '-';
    final String locale = AppText.isThai(context) ? 'th' : 'en';
    return DateFormat('d MMM yyyy', locale).format(dateTime);
  }

  /// Prefer live profile [displayName], then denormalized [listing.sellerName].
  String _resolvedSellerDisplayName({
    required Map<String, dynamic>? sellerProfile,
    required ListingModel listing,
  }) {
    final String fromProfile =
        (sellerProfile?['displayName'] as String?)?.trim() ?? '';
    if (fromProfile.isNotEmpty) return fromProfile;
    final String fromListing = listing.sellerName.trim();
    if (fromListing.isNotEmpty) return fromListing;
    return AppText.t(context, 'ไม่ระบุชื่อ', 'Name not set');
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

  /// [wa.me](https://wa.me) expects digits only, country code, no leading + or 00.
  String? _whatsappDigitsFromSellerPhone(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final String? thaiE164 = formatThaiMobileToE164(trimmed);
    if (thaiE164 != null) {
      return thaiE164.replaceFirst(RegExp(r'^\+'), '');
    }
    final String digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) return null;
    if (digitsOnly.startsWith('0') && digitsOnly.length >= 10) {
      return '66${digitsOnly.substring(1)}';
    }
    if (digitsOnly.length >= 8 && digitsOnly.length <= 15) {
      return digitsOnly;
    }
    return null;
  }

  Future<bool> _launchExternal(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<void> _openContact(ListingModel listing) async {
    if (listing.sellerLine.trim().isNotEmpty) {
      final String lineId = listing.sellerLine.trim().replaceFirst('@', '');
      final Uri lineUri = Uri.parse('line://ti/p/~$lineId');
      if (await _launchExternal(lineUri)) return;
      final Uri lineWebUri = Uri.parse('https://line.me/ti/p/~$lineId');
      if (await _launchExternal(lineWebUri)) return;
    }

    final String? phoneDigits = _whatsappDigitsFromSellerPhone(
      listing.sellerPhone,
    );
    if (phoneDigits == null || phoneDigits.isEmpty) {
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
    final Uri whatsappHttps = Uri.parse('https://wa.me/$phoneDigits');
    if (await _launchExternal(whatsappHttps)) return;
    final Uri whatsappDeepLink = Uri.parse(
      'whatsapp://send?phone=$phoneDigits',
    );
    if (await _launchExternal(whatsappDeepLink)) return;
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

  Widget _likeActionButton(ListingModel listing) {
    final User? authUser = FirebaseAuth.instance.currentUser;
    if (authUser == null) {
      return IconButton(
        icon: const Icon(Icons.favorite_border),
        tooltip: AppText.t(context, 'ถูกใจ', 'Like'),
        onPressed: () {
          _showSnack(
            AppText.t(
              context,
              'กรุณาเข้าสู่ระบบเพื่อบันทึกรายการโปรด',
              'Please sign in to save favourites.',
            ),
          );
        },
      );
    }
    return StreamBuilder<bool>(
      stream: _likeService.watchLiked(
        userId: authUser.uid,
        listingId: listing.listingId,
      ),
      builder: (_, AsyncSnapshot<bool> snapshot) {
        final bool liked = snapshot.data ?? false;
        return IconButton(
          icon: Icon(liked ? Icons.favorite : Icons.favorite_border),
          color: liked ? AppColors.danger : AppColors.white,
          tooltip: AppText.t(context, 'ถูกใจ', 'Like'),
          onPressed: () async {
            try {
              await _likeService.setLiked(
                userId: authUser.uid,
                listingId: listing.listingId,
                liked: !liked,
              );
            } catch (_) {
              if (!mounted) return;
              _showSnack(
                AppText.t(
                  context,
                  'ไม่สามารถอัปเดตได้ กรุณาลองใหม่',
                  'Could not update like. Please try again.',
                ),
              );
            }
          },
        );
      },
    );
  }

  Future<void> _shareListing(ListingModel listing) async {
    await ListingShare.shareListing(context, listing);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _listingOpenForOffers(ListingModel listing) {
    if (listing.status == 'sold' || listing.status == 'inactive') return false;
    if (_isExpired(listing)) return false;
    return true;
  }

  Future<void> _openInAppChat({
    required ListingModel listing,
    required String buyerId,
    required String sellerId,
  }) async {
    try {
      final convo = await _conversationService.getOrCreateConversation(
        listingId: listing.listingId,
        buyerId: buyerId,
        sellerId: sellerId,
      );
      if (!mounted) return;
      if (convo == null) {
        _showSnack(
          AppText.t(context, 'เปิดแชทไม่สำเร็จ', 'Could not open chat.'),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConversationThreadScreen(
            conversationId: convo.conversationId,
            title: AppText.t(context, 'แชท', 'Chat'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        AppText.t(context, 'เปิดแชทไม่สำเร็จ', 'Could not open chat.'),
      );
    }
  }

  Future<void> _submitOffer({
    required ListingModel listing,
    required User user,
  }) async {
    if (_submittingOffer) return;
    if (!_listingOpenForOffers(listing)) {
      _showSnack(
        AppText.t(
          context,
          'ประกาศนี้ไม่รับข้อเสนอใหม่',
          'This listing is not accepting new offers.',
        ),
      );
      return;
    }
    final String raw = _offerComposer.text.trim().replaceAll(',', '');
    final double? amount = double.tryParse(raw);
    if (amount == null || amount <= 0) {
      _showSnack(
        AppText.t(context, 'กรุณากรอกราคาที่ถูกต้อง', 'Enter a valid price.'),
      );
      return;
    }
    if (isNegotiablePriceUnit(listing.priceUnit) && listing.price > 0) {
      final double floor = listing.price * negotiableMinimumOfferFraction;
      if (amount < floor - 1e-9) {
        _showSnack(
          AppText.t(
            context,
            'ข้อเสนอต้องไม่ต่ำกว่า ${(negotiableMinimumOfferFraction * 100).toStringAsFixed(0)}% ของราคาอ้างอิง (ขั้นต่ำ ฿${floor.toStringAsFixed(0)})',
            'Offers must be at least ${(negotiableMinimumOfferFraction * 100).toStringAsFixed(0)}% of the list price (minimum ฿${floor.toStringAsFixed(0)}).',
          ),
        );
        return;
      }
    }
    setState(() => _submittingOffer = true);
    try {
      final convo = await _conversationService.getOrCreateConversation(
        listingId: listing.listingId,
        buyerId: user.uid,
        sellerId: listing.sellerId,
      );
      final OfferCreateResult result = await _offerService.createOffer(
        listingId: listing.listingId,
        buyerId: user.uid,
        sellerId: listing.sellerId,
        amount: amount,
        conversationId: convo?.conversationId ?? '',
      );
      if (!mounted) return;
      if (result.isSuccess) {
        _showSnack(AppText.t(context, 'ส่งข้อเสนอแล้ว', 'Offer sent.'));
        _offerComposer.clear();
      } else {
        final OfferCreateFailureKind? k = result.failureKind;
        if (k == OfferCreateFailureKind.permissionDenied) {
          final String? d = result.detail?.trim();
          _showSnack(
            AppText.t(
              context,
              d != null && d.isNotEmpty
                  ? 'บันทึกข้อเสนอไม่ได้: $d'
                  : 'บันทึกข้อเสนอไม่ได้ (Firestore ปฏิเสธ) ให้เผยแพร่กฎล่าสุดและลองใหม่',
              d != null && d.isNotEmpty
                  ? 'Could not save offer: $d'
                  : 'Firestore refused this save. Deploy the latest firestore.rules and try again.',
            ),
          );
        } else if (k == OfferCreateFailureKind.unavailable) {
          _showSnack(
            AppText.t(
              context,
              'เครือข่ายไม่เสถียร กรุณาลองใหม่',
              'Network issue. Please try again.',
            ),
          );
        } else if (k == OfferCreateFailureKind.blockedActiveOffer) {
          _showSnack(
            AppText.t(
              context,
              'ส่งข้อเสนอไม่ได้ (ยังมีข้อเสนอที่รออยู่สำหรับประกาศนี้ หรือข้อเสนอถูกรับแล้ว)',
              'Could not send a new offer on this listing: your account already has a pending or accepted offer here. Cancel the pending offer or check Offers you sent.',
            ),
          );
        } else {
          _showSnack(
            AppText.t(
              context,
              'ส่งข้อเสนอไม่สำเร็จ กรุณาลองใหม่',
              'Could not send offer. Please try again.',
            ),
          );
        }
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        AppText.t(context, 'ส่งข้อเสนอไม่สำเร็จ', 'Could not send offer.'),
      );
    } finally {
      if (mounted) setState(() => _submittingOffer = false);
    }
  }

  Future<void> _submitListedPricePurchase({
    required ListingModel listing,
    required User user,
  }) async {
    if (_submittingOffer) return;
    if (!_listingOpenForOffers(listing)) {
      _showSnack(
        AppText.t(
          context,
          'ประกาศนี้ไม่รับการซื้อผ่านแอปในขณะนี้',
          'This listing is not accepting in-app purchases right now.',
        ),
      );
      return;
    }
    final double price = listing.price;
    if (price <= 0) {
      _showSnack(
        AppText.t(
          context,
          'ประกาศนี้ไม่มีราคาประกาศสำหรับซื้อผ่านแอป',
          'This listing has no listed price for an in-app purchase.',
        ),
      );
      return;
    }
    setState(() => _submittingOffer = true);
    try {
      final convo = await _conversationService.getOrCreateConversation(
        listingId: listing.listingId,
        buyerId: user.uid,
        sellerId: listing.sellerId,
      );
      final OfferCreateResult result = await _offerService.createOffer(
        listingId: listing.listingId,
        buyerId: user.uid,
        sellerId: listing.sellerId,
        amount: price,
        conversationId: convo?.conversationId ?? '',
      );
      if (!mounted) return;
      if (result.isSuccess) {
        _showSnack(
          AppText.t(
            context,
            'ส่งคำขอซื้อตามราคาประกาศแล้ว รอผู้ขายยืนยัน',
            'Purchase request sent at the listed price. Waiting for the seller.',
          ),
        );
      } else {
        final OfferCreateFailureKind? k = result.failureKind;
        if (k == OfferCreateFailureKind.permissionDenied) {
          final String? d = result.detail?.trim();
          _showSnack(
            AppText.t(
              context,
              d != null && d.isNotEmpty
                  ? 'บันทึกไม่ได้: $d'
                  : 'บันทึกไม่ได้ (Firestore ปฏิเสธ) ให้เผยแพร่กฎล่าสุดและลองใหม่',
              d != null && d.isNotEmpty
                  ? 'Could not save: $d'
                  : 'Firestore refused this save. Deploy the latest firestore.rules and try again.',
            ),
          );
        } else if (k == OfferCreateFailureKind.unavailable) {
          _showSnack(
            AppText.t(
              context,
              'เครือข่ายไม่เสถียร กรุณาลองใหม่',
              'Network issue. Please try again.',
            ),
          );
        } else if (k == OfferCreateFailureKind.blockedActiveOffer) {
          _showSnack(
            AppText.t(
              context,
              'ส่งไม่ได้ (ยังมีคำขอที่รออยู่สำหรับประกาศนี้)',
              'Could not send: you already have a pending or accepted request on this listing.',
            ),
          );
        } else {
          _showSnack(
            AppText.t(
              context,
              'ส่งคำขอไม่สำเร็จ กรุณาลองใหม่',
              'Could not submit request. Please try again.',
            ),
          );
        }
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        AppText.t(context, 'ส่งคำขอไม่สำเร็จ', 'Could not submit request.'),
      );
    } finally {
      if (mounted) setState(() => _submittingOffer = false);
    }
  }

  Future<void> _sellerAcceptOffer({
    required ListingModel listing,
    required OfferModel offer,
  }) async {
    if (_respondingOffer) return;
    setState(() => _respondingOffer = true);
    try {
      final String? err = await _offerSellerActions.acceptOffer(
        listing: listing,
        offer: offer,
      );
      if (!mounted) return;
      if (err == 'stale') {
        _showSnack(
          AppText.t(
            context,
            'ข้อเสนอนี้หมดอายุแล้ว',
            'This offer has expired.',
          ),
        );
      } else if (err == 'tx_failed') {
        _showSnack(AppText.t(context, 'ยืนยันไม่สำเร็จ', 'Could not accept.'));
      } else {
        _showSnack(AppText.t(context, 'รับข้อเสนอแล้ว', 'Offer accepted.'));
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(AppText.t(context, 'ยืนยันไม่สำเร็จ', 'Could not accept.'));
    } finally {
      if (mounted) setState(() => _respondingOffer = false);
    }
  }

  Future<void> _sellerDeclineOffer({
    required ListingModel listing,
    required OfferModel offer,
  }) async {
    if (_respondingOffer) return;
    setState(() => _respondingOffer = true);
    try {
      final String? err = await _offerSellerActions.declineOffer(
        listing: listing,
        offer: offer,
      );
      if (!mounted) return;
      if (err == 'stale') {
        _showSnack(
          AppText.t(
            context,
            'ข้อเสนอนี้หมดอายุแล้ว',
            'This offer has expired.',
          ),
        );
      } else {
        _showSnack(AppText.t(context, 'ปฏิเสธข้อเสนอแล้ว', 'Offer declined.'));
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(AppText.t(context, 'ทำรายการไม่สำเร็จ', 'Action failed.'));
    } finally {
      if (mounted) setState(() => _respondingOffer = false);
    }
  }

  Future<void> _sellerMarkAsSold(ListingModel listing) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (!_isAdmin && (user == null || user.uid.trim() != listing.sellerId.trim())) {
      _showSnack(AppText.t(context, 'ไม่มีสิทธิ์', 'Not allowed.'));
      return;
    }
    if (listing.status == 'sold') {
      _showSnack(AppText.t(context, 'ประกาศนี้ขายแล้ว', 'Already sold.'));
      return;
    }
    if (_respondingOffer) return;
    setState(() => _respondingOffer = true);
    try {
      final bool? ok = await _listingService.updateListing(
        listing.copyWith(status: 'sold', soldAt: DateTime.now()),
      );
      if (ok == true) {
        try {
          final existing = await _transactionService
              .fetchMyTransactionForListing(
                listingId: listing.listingId,
                userId: listing.sellerId,
              );
          if (existing == null) {
            await _transactionService.createManualSaleTransaction(
              listingId: listing.listingId,
              sellerId: listing.sellerId,
              agreedAmount: listing.price,
            );
          }
        } catch (_) {}
        if (!mounted) return;
        _showSnack(AppText.t(context, 'บันทึกเป็นขายแล้ว', 'Marked as sold.'));
      } else {
        if (!mounted) return;
        _showSnack(
          AppText.t(
            context,
            'เปลี่ยนสถานะไม่สำเร็จ',
            'Failed to update status.',
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(AppText.t(context, 'ทำรายการไม่สำเร็จ', 'Action failed.'));
    } finally {
      if (mounted) setState(() => _respondingOffer = false);
    }
  }

  Future<void> _sellerDeleteListing(ListingModel listing) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (!_isAdmin && (user == null || user.uid.trim() != listing.sellerId.trim())) {
      _showSnack(AppText.t(context, 'ไม่มีสิทธิ์', 'Not allowed.'));
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppText.t(ctx, 'ลบประกาศ', 'Remove Listing')),
        content: Text(
          AppText.t(
            ctx,
            'ต้องการลบ "${listing.title}" ใช่หรือไม่?',
            'Remove "${listing.title}"?',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppText.t(ctx, 'ยกเลิก', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: AppColors.white,
            ),
            child: Text(AppText.t(ctx, 'ลบ', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final bool? ok = await _listingService.deleteListing(listing.listingId);
      if (!mounted) return;
      if (ok == true) {
        _showSnack(AppText.t(context, 'ลบประกาศแล้ว', 'Listing deleted.'));
        Navigator.of(context).pop();
      } else {
        _showSnack(
          AppText.t(context, 'ลบประกาศไม่สำเร็จ', 'Failed to delete.'),
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(AppText.t(context, 'ลบประกาศไม่สำเร็จ', 'Failed to delete.'));
    }
  }

  void _sellerEditListing(ListingModel listing) {
    final User? user = FirebaseAuth.instance.currentUser;
    if (!_isAdmin && (user == null || user.uid.trim() != listing.sellerId.trim())) {
      _showSnack(AppText.t(context, 'ไม่มีสิทธิ์', 'Not allowed.'));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CreateListingScreen(),
        settings: RouteSettings(
          arguments: <String, dynamic>{'listing': listing},
        ),
      ),
    );
  }

  Future<void> _adminSetSellerDisabled({
    required String sellerId,
    required bool disabled,
  }) async {
    if (!_isAdmin) {
      _showSnack(AppText.t(context, 'ไม่มีสิทธิ์', 'Not allowed.'));
      return;
    }

    final TextEditingController reasonController = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          disabled
              ? AppText.t(ctx, 'บล็อกผู้ใช้', 'Block user')
              : AppText.t(ctx, 'ปลดบล็อกผู้ใช้', 'Unblock user'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('UID: $sellerId'),
            if (disabled) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: reasonController,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: AppText.t(ctx, 'เหตุผล (ไม่บังคับ)', 'Reason (optional)'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppText.t(ctx, 'ยกเลิก', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor:
                  disabled ? Colors.red.shade700 : AppColors.primaryGreen,
              foregroundColor: AppColors.white,
            ),
            child: Text(
              disabled ? AppText.t(ctx, 'บล็อก', 'Block') : AppText.t(ctx, 'ปลดบล็อก', 'Unblock'),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final bool ok = await _adminUserManagementService.setUserDisabled(
      uid: sellerId,
      disabled: disabled,
      reason: disabled ? reasonController.text.trim() : null,
    );
    if (!mounted) return;
    _showSnack(
      ok
          ? (disabled
                ? AppText.t(context, 'บล็อกบัญชีแล้ว', 'User blocked.')
                : AppText.t(context, 'ปลดบล็อกแล้ว', 'User unblocked.'))
          : AppText.t(
              context,
              'ทำรายการไม่สำเร็จ (ตรวจสอบสิทธิ์แอดมิน/ฟังก์ชัน)',
              'Action failed (check admin claim / functions deploy).',
            ),
    );
  }

  Future<void> _buyerCancelOffer({
    required ListingModel listing,
    required OfferModel offer,
  }) async {
    if (_respondingOffer) return;
    setState(() => _respondingOffer = true);
    try {
      await _offerService.buyerCancel(
        listingId: listing.listingId,
        offerId: offer.offerId,
      );
      if (!mounted) return;
      _showSnack(AppText.t(context, 'ยกเลิกข้อเสนอแล้ว', 'Offer cancelled.'));
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        AppText.t(context, 'ยกเลิกไม่สำเร็จ', 'Could not cancel offer.'),
      );
    } finally {
      if (mounted) setState(() => _respondingOffer = false);
    }
  }

  String _buyerOfferStatusLabel(OfferModel offer) {
    if (offer.displayAsExpired) {
      return AppText.t(context, 'หมดอายุ', 'Expired');
    }
    return switch (offer.status) {
      'pending' => AppText.t(context, 'รอตอบรับ', 'Pending'),
      'accepted' => AppText.t(context, 'ยอมรับแล้ว', 'Accepted'),
      'declined' => AppText.t(context, 'ปฏิเสธ', 'Declined'),
      'cancelled' => AppText.t(context, 'ยกเลิก', 'Cancelled'),
      'expired' => AppText.t(context, 'หมดอายุ', 'Expired'),
      _ => offer.status,
    };
  }

  String _sellerOfferStatusLabel(OfferModel offer) {
    if (offer.displayAsExpired) {
      return AppText.t(context, 'หมดอายุ', 'Expired');
    }
    return switch (offer.status) {
      'pending' => AppText.t(context, 'รอตอบรับ', 'Pending'),
      'accepted' => AppText.t(context, 'ยอมรับแล้ว', 'Accepted'),
      'declined' => AppText.t(context, 'ปฏิเสธ', 'Declined'),
      'cancelled' => AppText.t(context, 'ยกเลิก', 'Cancelled'),
      'expired' => AppText.t(context, 'หมดอายุ', 'Expired'),
      _ => offer.status,
    };
  }

  Widget _offerSection(ListingModel listing) {
    final User? user = FirebaseAuth.instance.currentUser;
    final bool isSeller = user != null && user.uid == listing.sellerId;
    final bool negotiable = isNegotiablePriceUnit(listing.priceUnit);

    if (user == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.primaryTint06,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          AppText.t(
            context,
            'เข้าสู่ระบบเพื่อซื้อตามราคาประกาศ เสนอราคา หรือแชทในแอป',
            'Sign in to buy at the listed price, make an offer, or chat in-app.',
          ),
        ),
      );
    }

    if (isSeller) {
      return _sellerOffersSection(listing);
    }

    if (negotiable) {
      if (!_listingOpenForOffers(listing)) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primaryTint06,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            AppText.t(
              context,
              'ประกาศนี้ไม่รับข้อเสนอใหม่',
              'This listing is not accepting new offers.',
            ),
          ),
        );
      }
      return StreamBuilder<OfferModel?>(
        stream: _offerService.watchMyLatestOffer(
          listingId: listing.listingId,
          buyerId: user.uid,
        ),
        builder: (context, snap) {
          if (snap.hasError) {
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryTint06,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                AppText.t(
                  context,
                  'โหลดข้อเสนอของคุณไม่สำเร็จ กรุณาลองใหม่',
                  'Could not load your offer for this listing. Please try again.',
                ),
              ),
            );
          }
          final OfferModel? offer = snap.data;
          final bool showComposer = offer == null || !offer.blocksBuyerNewOffer;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryTint06,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (showComposer)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: _offerComposer,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(fontSize: 15, height: 1.2),
                              decoration: InputDecoration(
                                prefixText: '฿ ',
                                prefixStyle: TextStyle(
                                  fontSize: 15,
                                  color: Colors.grey.shade800,
                                ),
                                hintText: AppText.t(
                                  context,
                                  'เสนอราคา — ขั้นต่ำ 80% ของราคาประกาศ (ลดได้ ≤20%)',
                                  'Offer amount — min 80% of list (max 20% off)',
                                ),
                                hintStyle: TextStyle(
                                  fontSize: 11,
                                  height: 1.15,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w400,
                                ),
                                hintMaxLines: 1,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _submittingOffer
                                ? null
                                : () => _submitOffer(
                                    listing: listing,
                                    user: user,
                                  ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryGreen,
                              foregroundColor: AppColors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              minimumSize: const Size(0, 40),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: _submittingOffer
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.white,
                                    ),
                                  )
                                : Text(AppText.t(context, 'ส่ง', 'Send')),
                          ),
                        ],
                      )
                    else
                      Text(
                        AppText.t(
                          context,
                          'คุณมีข้อเสนอที่ยังใช้ได้สำหรับประกาศนี้ — รอผู้ขายตอบรับหรือกดยกเลิกด้านล่าง',
                          'You already have an active offer on this listing. Wait for the seller or cancel below.',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.25,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _openInAppChat(
                        listing: listing,
                        buyerId: user.uid,
                        sellerId: listing.sellerId,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryGreen,
                        side: const BorderSide(color: AppColors.primaryGreen),
                      ),
                      icon: const Icon(Icons.lock_outline),
                      label: Text(
                        AppText.t(
                          context,
                          'แชทในแอป (ปลอดภัย)',
                          'Chat in-app (secure)',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (offer != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  AppText.t(
                    context,
                    'ข้อเสนอของคุณ: ฿${offer.amount.toStringAsFixed(0)} · ${_buyerOfferStatusLabel(offer)}',
                    'Your offer: ฿${offer.amount.toStringAsFixed(0)} · ${_buyerOfferStatusLabel(offer)}',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (offer.status == 'pending') ...<Widget>[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _respondingOffer
                        ? null
                        : () =>
                              _buyerCancelOffer(listing: listing, offer: offer),
                    icon: const Icon(Icons.close, size: 18),
                    label: Text(
                      AppText.t(context, 'ยกเลิกข้อเสนอ', 'Cancel offer'),
                    ),
                  ),
                ],
              ],
            ],
          );
        },
      );
    }

    return _buyerFixedPricePurchaseSection(listing, user);
  }

  Widget _sellerOffersSection(ListingModel listing) {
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
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  AppText.t(context, 'ข้อเสนอจากผู้ซื้อ', 'Buyer offers'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              if (listing.status != 'sold')
                OutlinedButton(
                  onPressed: _respondingOffer
                      ? null
                      : () => _sellerMarkAsSold(listing),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange.shade800,
                    side: BorderSide(color: Colors.orange.shade200),
                  ),
                  child: Text(AppText.t(context, 'ขายแล้ว', 'Mark sold')),
                ),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<List<OfferModel>>(
            stream: _offerService.watchOffers(
              listingId: listing.listingId,
              sellerId: listing.sellerId,
            ),
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(
                  AppText.t(
                    context,
                    'โหลดข้อเสนอไม่สำเร็จ กรุณาลองใหม่',
                    'Could not load offers. Please try again.',
                  ),
                );
              }
              final List<OfferModel> offers = snap.data ?? const <OfferModel>[];
              if (offers.isEmpty) {
                return Text(
                  AppText.t(context, 'ยังไม่มีข้อเสนอ', 'No offers yet.'),
                );
              }
              final List<OfferModel> deduped = OfferModel.dedupeByBuyer(
                offers,
              ).take(24).toList();
              return Column(
                children: deduped
                    .map((OfferModel offer) {
                      final String statusLabel = _sellerOfferStatusLabel(offer);
                      final bool canRespond =
                          listing.status != 'sold' && offer.sellerCanRespond;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '฿${offer.amount.toStringAsFixed(0)} · $statusLabel',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AsyncBuyerSummary(buyerId: offer.buyerId),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed: () => _openInAppChat(
                                    listing: listing,
                                    buyerId: offer.buyerId,
                                    sellerId: listing.sellerId,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primaryGreen,
                                    side: const BorderSide(
                                      color: AppColors.primaryGreen,
                                    ),
                                  ),
                                  icon: const Icon(Icons.lock_outline),
                                  label: Text(
                                    AppText.t(context, 'แชท', 'Chat'),
                                  ),
                                ),
                                if (canRespond)
                                  FilledButton(
                                    onPressed: _respondingOffer
                                        ? null
                                        : () => _sellerAcceptOffer(
                                            listing: listing,
                                            offer: offer,
                                          ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primaryGreen,
                                      foregroundColor: AppColors.white,
                                    ),
                                    child: Text(
                                      AppText.t(context, 'รับ', 'Accept'),
                                    ),
                                  ),
                                if (canRespond)
                                  OutlinedButton(
                                    onPressed: _respondingOffer
                                        ? null
                                        : () => _sellerDeclineOffer(
                                            listing: listing,
                                            offer: offer,
                                          ),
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
                            ),
                          ],
                        ),
                      );
                    })
                    .toList(growable: false),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buyerFixedPricePurchaseSection(ListingModel listing, User user) {
    if (!_listingOpenForOffers(listing)) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.primaryTint06,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          AppText.t(
            context,
            'ประกาศนี้ไม่รับการซื้อผ่านแอปในขณะนี้',
            'This listing is not accepting in-app purchases right now.',
          ),
        ),
      );
    }
    if (listing.price <= 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.primaryTint06,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          AppText.t(
            context,
            'ประกาศนี้ไม่มีราคาประกาศสำหรับซื้อผ่านแอป',
            'This listing has no listed price for an in-app purchase.',
          ),
        ),
      );
    }
    return StreamBuilder<OfferModel?>(
      stream: _offerService.watchMyLatestOffer(
        listingId: listing.listingId,
        buyerId: user.uid,
      ),
      builder: (context, snap) {
        if (snap.hasError) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primaryTint06,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              AppText.t(
                context,
                'โหลดสถานะไม่สำเร็จ กรุณาลองใหม่',
                'Could not load your purchase request. Please try again.',
              ),
            ),
          );
        }
        final OfferModel? offer = snap.data;
        final bool showBuy = offer == null || !offer.blocksBuyerNewOffer;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                      'ราคาขายตามประกาศ ฿${listing.price.toStringAsFixed(0)} — กดยืนยันเพื่อให้ผู้ขายรับทราบ',
                      'Listed price ฿${listing.price.toStringAsFixed(0)} — confirm to notify the seller.',
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.25,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (showBuy)
                    FilledButton.icon(
                      onPressed: _submittingOffer
                          ? null
                          : () => _submitListedPricePurchase(
                              listing: listing,
                              user: user,
                            ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: AppColors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      icon: _submittingOffer
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Icon(Icons.shopping_cart_checkout_outlined),
                      label: Text(
                        AppText.t(
                          context,
                          'ซื้อตามราคาประกาศ',
                          'Buy at listed price',
                        ),
                      ),
                    )
                  else
                    Text(
                      AppText.t(
                        context,
                        'คุณมีคำขอซื้อที่ยังใช้ได้สำหรับประกาศนี้ — รอผู้ขายตอบรับหรือกดยกเลิกด้านล่าง',
                        'You already have an active purchase request. Wait for the seller or cancel below.',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _openInAppChat(
                      listing: listing,
                      buyerId: user.uid,
                      sellerId: listing.sellerId,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryGreen,
                      side: const BorderSide(color: AppColors.primaryGreen),
                    ),
                    icon: const Icon(Icons.lock_outline),
                    label: Text(
                      AppText.t(
                        context,
                        'แชทในแอป (ปลอดภัย)',
                        'Chat in-app (secure)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (offer != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                AppText.t(
                  context,
                  'คำขอซื้อ: ฿${offer.amount.toStringAsFixed(0)} · ${_buyerOfferStatusLabel(offer)}',
                  'Your request: ฿${offer.amount.toStringAsFixed(0)} · ${_buyerOfferStatusLabel(offer)}',
                ),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (offer.status == 'pending') ...<Widget>[
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _respondingOffer
                      ? null
                      : () => _buyerCancelOffer(listing: listing, offer: offer),
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(
                    AppText.t(context, 'ยกเลิกคำขอ', 'Cancel request'),
                  ),
                ),
              ],
            ],
          ],
        );
      },
    );
  }

  Widget _transactionSection(ListingModel listing) {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    return FutureBuilder(
      future: _transactionService.fetchMyTransactionForListing(
        listingId: listing.listingId,
        userId: user.uid,
      ),
      builder: (context, snap) {
        final tx = snap.data;
        if (snap.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        if (tx == null) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                AppText.t(context, 'มีการตกลงซื้อขายแล้ว', 'Agreement found'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                AppText.t(
                  context,
                  'ราคาที่ตกลง: ฿${tx.agreedAmount.toStringAsFixed(0)}',
                  'Agreed: ฿${tx.agreedAmount.toStringAsFixed(0)}',
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TransactionDetailScreen(
                        transactionId: tx.transactionId,
                      ),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: AppColors.white,
                ),
                icon: const Icon(Icons.verified_outlined),
                label: Text(
                  AppText.t(context, 'ดูรายการ/ให้คะแนน', 'View / Rate'),
                ),
              ),
            ],
          ),
        );
      },
    );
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
        final User? currentUser = FirebaseAuth.instance.currentUser;
        final bool isSeller =
            currentUser != null &&
            currentUser.uid.trim() == listing.sellerId.trim();
        final bool canManage = isSeller || _isAdmin;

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
              if (canManage)
                PopupMenuButton<String>(
                  tooltip: AppText.t(context, 'จัดการประกาศ', 'Manage listing'),
                  icon: const Icon(Icons.more_vert),
                  onSelected: (value) async {
                    if (value == 'edit') {
                      _sellerEditListing(listing);
                      return;
                    }
                    if (value == 'sold') {
                      await _sellerMarkAsSold(listing);
                      return;
                    }
                    if (value == 'delete') {
                      await _sellerDeleteListing(listing);
                      return;
                    }
                    if (value == 'blockSeller') {
                      await _adminSetSellerDisabled(
                        sellerId: listing.sellerId,
                        disabled: true,
                      );
                      return;
                    }
                    if (value == 'unblockSeller') {
                      await _adminSetSellerDisabled(
                        sellerId: listing.sellerId,
                        disabled: false,
                      );
                      return;
                    }
                  },
                  itemBuilder: (ctx) {
                    return <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'edit',
                        child: Text(
                          AppText.t(ctx, 'แก้ไขประกาศ', 'Edit listing'),
                        ),
                      ),
                      if (listing.status != 'sold')
                        PopupMenuItem<String>(
                          value: 'sold',
                          child: Text(
                            AppText.t(
                              ctx,
                              'ทำเครื่องหมายว่าขายแล้ว',
                              'Mark as sold',
                            ),
                          ),
                        ),
                      const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Text(
                          AppText.t(ctx, 'ลบประกาศ', 'Remove listing'),
                          style: TextStyle(color: Colors.red.shade700),
                        ),
                      ),
                      if (_isAdmin) ...<PopupMenuEntry<String>>[
                        const PopupMenuDivider(),
                        PopupMenuItem<String>(
                          value: 'blockSeller',
                          child: Text(
                            AppText.t(
                              ctx,
                              'บล็อกผู้ขาย (Hard block)',
                              'Hard block seller',
                            ),
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'unblockSeller',
                          child: Text(
                            AppText.t(ctx, 'ปลดบล็อกผู้ขาย', 'Unblock seller'),
                          ),
                        ),
                      ],
                    ];
                  },
                ),
              _likeActionButton(listing),
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: AppText.t(context, 'แชร์ประกาศ', 'Share Listing'),
                onPressed: () => _shareListing(listing),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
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
                                enableInfiniteScroll: listing.images.length > 1,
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
                                          borderRadius: BorderRadius.circular(
                                            99,
                                          ),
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
                              Builder(
                                builder: (BuildContext context) {
                                  final Color catAccent = listingCategoryAccent(
                                    listing.category,
                                  );
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: catAccent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        CategoryIcon(
                                          categoryKey: listing.category,
                                          size: 16,
                                          color: catAccent,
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
                                          style: TextStyle(
                                            color: catAccent,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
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
                                    subCategoryLabel(
                                      context,
                                      listing.subCategory,
                                    ),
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
                          ListingLocalizedTitleText(
                            listing: listing,
                            maxLines: 4,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            listingPriceDisplaySubtitle(context, listing),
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
                              final bool ratingLoading =
                                  sellerSnapshot.connectionState ==
                                      ConnectionState.waiting &&
                                  !sellerSnapshot.hasData;
                              final double rating = _sellerRating(sellerData);
                              final int ratingCount = _sellerRatingCount(
                                sellerData,
                              );
                              final DateTime? memberSince =
                                  _sellerMemberSince(sellerData) ??
                                  listing.createdAt;
                              final String resolvedSellerName =
                                  _resolvedSellerDisplayName(
                                    sellerProfile: sellerData,
                                    listing: listing,
                                  );
                              final String sellerTitle = isSeller
                                  ? AppText.t(
                                      context,
                                      'ผู้ขาย: $resolvedSellerName (คุณเป็นผู้ขาย)',
                                      'Seller: $resolvedSellerName (you are the seller)',
                                    )
                                  : AppText.t(
                                      context,
                                      'ผู้ขาย: ${listing.sellerName.isEmpty ? '-' : listing.sellerName}',
                                      'Seller: ${listing.sellerName.isEmpty ? '-' : listing.sellerName}',
                                    );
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
                                      sellerTitle,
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
                                    if (AppFeatureFlags
                                        .ratingsEnabled) ...<Widget>[
                                      const SizedBox(height: 8),
                                      Text(
                                        isSeller
                                            ? AppText.t(
                                                context,
                                                'คะแนนผู้ขายของคุณ',
                                                'Your seller rating',
                                              )
                                            : AppText.t(
                                                context,
                                                'คะแนนผู้ขาย',
                                                'Seller rating',
                                              ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey.shade800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      if (ratingLoading)
                                        const Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          child: Center(
                                            child: SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          ),
                                        )
                                      else
                                        Row(
                                          children: <Widget>[
                                            const Icon(
                                              Icons.star_rounded,
                                              size: 18,
                                              color: Colors.amber,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                ratingCount > 0
                                                    ? '${rating.toStringAsFixed(1)} (${AppText.t(context, '$ratingCount รีวิว', '$ratingCount reviews')})'
                                                    : '${rating.toStringAsFixed(1)} (${AppText.t(context, 'ยังไม่มีรีวิว', 'No reviews yet')})',
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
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
                          ListingLocalizedDescriptionBlock(
                            listing: listing,
                            emptyPlaceholder: AppText.t(
                              context,
                              'ผู้ขายไม่ได้ระบุรายละเอียดเพิ่มเติม',
                              'Seller did not provide additional details.',
                            ),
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
                          _transactionSection(listing),
                          const SizedBox(height: 12),
                          _offerSection(listing),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () => _openContact(listing),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryGreen,
                              foregroundColor: AppColors.white,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            icon: const Icon(Icons.chat_outlined),
                            label: Text(
                              AppText.t(
                                context,
                                'ติดต่อผู้ขาย',
                                'Contact Seller',
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => _callSeller(listing),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              foregroundColor: AppColors.primaryGreen,
                              side: const BorderSide(
                                color: AppColors.primaryGreen,
                              ),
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
          ),
        );
      },
    );
  }
}
