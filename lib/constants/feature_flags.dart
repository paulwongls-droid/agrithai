/// Compile-time feature toggles. Flip for Phase 2 when ready to ship ratings.
abstract final class AppFeatureFlags {
  /// Buyer/seller stars, reviews after completed transactions, and profile aggregates.
  static const bool ratingsEnabled = false;
}
