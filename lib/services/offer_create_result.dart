/// Outcome of [OfferService.createOffer] for clear UX and debugging.
enum OfferCreateFailureKind {
  blockedActiveOffer,
  permissionDenied,
  unavailable,
  unknown,
}

class OfferCreateResult {
  OfferCreateResult._success(String id)
    : offerId = id,
      failureKind = null,
      detail = null;

  OfferCreateResult._failure(this.failureKind, [this.detail]) : offerId = null;

  factory OfferCreateResult.success(String offerId) =>
      OfferCreateResult._success(offerId);

  factory OfferCreateResult.failure(
    OfferCreateFailureKind kind, [
    String? detail,
  ]) => OfferCreateResult._failure(kind, detail);

  final String? offerId;
  final OfferCreateFailureKind? failureKind;
  final String? detail;

  bool get isSuccess => offerId != null;
}
