import '../models/listing_model.dart';
import '../models/offer_model.dart';
import 'conversation_service.dart';
import 'listing_service.dart';
import 'offer_service.dart';
import 'transaction_service.dart';

/// Accept / decline buyer offers (shared by listing detail and received-offers list).
class OfferSellerActions {
  OfferSellerActions({
    OfferService? offerService,
    ConversationService? conversationService,
    TransactionService? transactionService,
    ListingService? listingService,
  })  : _offerService = offerService ?? OfferService(),
        _conversationService = conversationService ?? ConversationService(),
        _transactionService = transactionService ?? TransactionService(),
        _listingService = listingService ?? ListingService();

  final OfferService _offerService;
  final ConversationService _conversationService;
  final TransactionService _transactionService;
  final ListingService _listingService;

  Future<String?> acceptOffer({
    required ListingModel listing,
    required OfferModel offer,
  }) async {
    if (!offer.sellerCanRespond) {
      return 'stale';
    }
    final convo = offer.conversationId.trim().isNotEmpty
        ? null
        : await _conversationService.getOrCreateConversation(
            listingId: listing.listingId,
            buyerId: offer.buyerId,
            sellerId: offer.sellerId,
          );
    final String conversationId = offer.conversationId.trim().isNotEmpty
        ? offer.conversationId
        : (convo?.conversationId ?? '');
    final String? txId = await _transactionService.createTransaction(
      listingId: listing.listingId,
      buyerId: offer.buyerId,
      sellerId: offer.sellerId,
      offerId: offer.offerId,
      conversationId: conversationId,
      agreedAmount: offer.amount,
    );
    if (txId == null) return 'tx_failed';
    await _offerService.sellerRespond(
      listingId: listing.listingId,
      offerId: offer.offerId,
      status: 'accepted',
      transactionId: txId,
    );

    // Keep listing status as the single source of truth for "sold" across tabs.
    await _listingService.updateListing(
      listing.copyWith(status: 'sold', soldAt: DateTime.now()),
    );
    return null;
  }

  Future<String?> declineOffer({
    required ListingModel listing,
    required OfferModel offer,
  }) async {
    if (!offer.sellerCanRespond) {
      return 'stale';
    }
    await _offerService.sellerRespond(
      listingId: listing.listingId,
      offerId: offer.offerId,
      status: 'declined',
    );
    return null;
  }
}
