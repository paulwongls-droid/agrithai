import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/listing_categories.dart';
import '../constants/thai_provinces.dart';
import '../models/listing_model.dart';

class ListingService {
  final FirebaseFirestore _firestore;
  String? _lastWriteErrorDetail;
  bool _lastWriteRecoveredFromTimeout = false;

  static const Duration _firestoreTimeout = Duration(seconds: 90);
  static const int _maxWriteRetries = 3;
  static const Duration _marketSoldVisibility = Duration(days: 14);

  /// Fetch extra docs so client-side [_isVisibleInMarketplace] can still fill
  /// [visibleCap] slots after filtering stale sold listings.
  static const int _heroFirestoreFetchCap = 36;

  ListingService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  String? get lastWriteErrorDetail => _lastWriteErrorDetail;
  bool get lastWriteRecoveredFromTimeout => _lastWriteRecoveredFromTimeout;

  CollectionReference<Map<String, dynamic>> get _listings =>
      _firestore.collection('listings');

  /// Allocates a new Firestore document id (use before uploads so paths match).
  String allocateListingId() => _listings.doc().id;

  Future<String?> createListing(ListingModel listing) async {
    _lastWriteErrorDetail = null;
    _lastWriteRecoveredFromTimeout = false;
    final String id = listing.listingId.isEmpty
        ? allocateListingId()
        : listing.listingId;
    final ListingModel toWrite = listing.copyWith(listingId: id);
    try {
      await _runWriteWithRetry(
        () => _listings.doc(id).set(toWrite.toMap()).timeout(_firestoreTimeout),
      );
      return id;
    } on TimeoutException {
      final bool recovered = await _verifyWriteEventually(
        listingId: id,
        expected: toWrite,
      );
      if (recovered) {
        _lastWriteRecoveredFromTimeout = true;
        return id;
      }
      _lastWriteErrorDetail = _describeFirestoreError(
        TimeoutException(
          'Firestore request timed out and write could not be verified.',
        ),
      );
      return null;
    } catch (error) {
      _lastWriteErrorDetail = _describeFirestoreError(error);
      return null;
    }
  }

  /// Marketplace feed. [categories] / [regions] may each contain multiple Thai
  /// canonical values; omit or pass empty for no filter on that axis.
  /// Listings should store [ListingModel.region] for region filters to match.
  Stream<List<ListingModel>> getListings({
    List<String>? categories,
    List<String>? regions,
  }) {
    try {
      // NOTE: Avoid composite index requirements by not combining `whereIn(status)`
      // with `orderBy(createdAt)`. We fetch newest docs and filter client-side.
      Query<Map<String, dynamic>> query = _listings;

      final Set<String> allowedCats = listingMainCategories.toSet();
      final List<String> catFilter = <String>[];
      for (final String c in categories ?? const <String>[]) {
        final String t = c.trim();
        if (t.isNotEmpty && allowedCats.contains(t)) {
          catFilter.add(t);
        }
      }
      final Set<String> allowedRegs = thaiRegions.toSet();
      final List<String> regFilter = <String>[];
      for (final String r in regions ?? const <String>[]) {
        final String t = r.trim();
        if (t.isNotEmpty && allowedRegs.contains(t)) {
          regFilter.add(t);
        }
      }

      // Category/region query filters can also require composite indexes when
      // combined with orderBy. To keep onboarding smooth, filter client-side.

      return query
          .orderBy('createdAt', descending: true)
          .limit(_heroFirestoreFetchCap)
          .snapshots()
          .map((
        snapshot,
      ) {
        final Iterable<ListingModel> mapped = snapshot.docs.map(
          ListingModel.fromDocument,
        );
        final Iterable<ListingModel> statusOk = mapped.where(
          (ListingModel l) => l.status == 'active' || l.status == 'sold',
        );
        final Iterable<ListingModel> catsOk = catFilter.isEmpty
            ? statusOk
            : statusOk.where((ListingModel l) => catFilter.contains(l.category));
        final Iterable<ListingModel> regsOk = regFilter.isEmpty
            ? catsOk
            : catsOk.where((ListingModel l) => regFilter.contains(l.region));
        return regsOk.where(_isVisibleInMarketplace).toList();
      });
    } catch (_) {
      return Stream<List<ListingModel>>.value(const <ListingModel>[]);
    }
  }

  /// Newest marketplace-visible listings worldwide (no category / region query
  /// filters). Uses a capped Firestore read then applies the same visibility
  /// rules as [getListings] and returns at most [visibleCap] items.
  Stream<List<ListingModel>> streamLatestGlobalHeroListings({
    int visibleCap = 12,
  }) {
    try {
      // Avoid composite index requirement (whereIn(status) + orderBy(createdAt)).
      // Fetch newest docs and filter status client-side, like [getListings].
      return _listings
          .orderBy('createdAt', descending: true)
          .limit(_heroFirestoreFetchCap)
          .snapshots()
          .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
            final Iterable<ListingModel> mapped = snapshot.docs.map(
              ListingModel.fromDocument,
            );
            final Iterable<ListingModel> statusOk = mapped.where(
              (ListingModel l) => l.status == 'active' || l.status == 'sold',
            );
            return statusOk
                .where(_isVisibleInMarketplace)
                .take(visibleCap)
                .toList();
          });
    } catch (_) {
      return Stream<List<ListingModel>>.value(const <ListingModel>[]);
    }
  }

  Stream<List<ListingModel>> getMyListings(String sellerId) {
    try {
      return _listings
          .where('sellerId', isEqualTo: sellerId)
          .snapshots()
          .map((snapshot) {
            final List<ListingModel> out =
                snapshot.docs.map(ListingModel.fromDocument).toList();
            out.sort((a, b) {
              final DateTime ta = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              final DateTime tb = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              return tb.compareTo(ta);
            });
            return out;
          });
    } catch (_) {
      return Stream<List<ListingModel>>.value(const <ListingModel>[]);
    }
  }

  Stream<ListingModel?> watchListingById(String listingId) {
    try {
      return _listings.doc(listingId).snapshots().map((doc) {
        if (!doc.exists) return null;
        return ListingModel.fromDocument(doc);
      });
    } catch (_) {
      return Stream<ListingModel?>.value(null);
    }
  }

  Future<ListingModel?> fetchListingById(
    String listingId, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> doc = await _listings
          .doc(listingId)
          .get()
          .timeout(timeout);
      if (!doc.exists) return null;
      return ListingModel.fromDocument(doc);
    } catch (_) {
      return null;
    }
  }

  Future<bool?> updateListing(
    ListingModel listing, {
    bool clearMachineTranslations = false,
  }) async {
    _lastWriteErrorDetail = null;
    _lastWriteRecoveredFromTimeout = false;
    try {
      await _runWriteWithRetry(
        () => _listings
            .doc(listing.listingId)
            .update(
              listing.toMapForSellerUpdate(
                clearMachineTranslations: clearMachineTranslations,
              ),
            )
            .timeout(_firestoreTimeout),
      );
      return true;
    } on TimeoutException {
      final bool recovered = await _verifyWriteEventually(
        listingId: listing.listingId,
        expected: listing,
      );
      if (recovered) {
        _lastWriteRecoveredFromTimeout = true;
        return true;
      }
      _lastWriteErrorDetail = _describeFirestoreError(
        TimeoutException(
          'Firestore request timed out and write could not be verified.',
        ),
      );
      return null;
    } catch (error) {
      _lastWriteErrorDetail = _describeFirestoreError(error);
      return null;
    }
  }

  Future<bool?> deleteListing(String listingId) async {
    try {
      await _listings.doc(listingId).delete();
      return true;
    } catch (_) {
      return null;
    }
  }

  Future<bool?> incrementViewCount(String listingId) async {
    try {
      await _listings.doc(listingId).update(<String, dynamic>{
        'viewCount': FieldValue.increment(1),
      });
      return true;
    } catch (_) {
      return null;
    }
  }

  String _describeFirestoreError(Object error) {
    if (error is TimeoutException) {
      return 'Firestore request timed out. Check your network and try again.';
    }
    if (error is FirebaseException) {
      final String code = error.code.trim().toLowerCase();
      final String reason = switch (code) {
        'permission-denied' => 'Permission denied by Firestore rules.',
        'unauthenticated' => 'You are not signed in.',
        'unavailable' => 'Firestore is temporarily unavailable.',
        'deadline-exceeded' => 'Firestore request timed out.',
        _ => error.message?.trim().isNotEmpty == true
            ? error.message!.trim()
            : 'Unknown Firestore error.',
      };
      return '[$code] $reason';
    }
    return error.toString();
  }

  Future<void> _runWriteWithRetry(Future<void> Function() write) async {
    Object? lastError;
    for (int attempt = 1; attempt <= _maxWriteRetries; attempt++) {
      try {
        await write();
        return;
      } catch (error) {
        lastError = error;
        if (attempt >= _maxWriteRetries || !_isRetryableError(error)) {
          rethrow;
        }
        await Future<void>.delayed(Duration(milliseconds: 600 * attempt));
      }
    }
    if (lastError != null) {
      throw lastError;
    }
  }

  bool _isRetryableError(Object error) {
    if (error is TimeoutException) return true;
    if (error is FirebaseException) {
      final String code = error.code.trim().toLowerCase();
      return code == 'deadline-exceeded' ||
          code == 'unavailable' ||
          code == 'aborted' ||
          code == 'internal';
    }
    return false;
  }

  Future<bool> _verifyWriteEventually({
    required String listingId,
    required ListingModel expected,
  }) async {
    for (int attempt = 0; attempt < 4; attempt++) {
      try {
        final DocumentSnapshot<Map<String, dynamic>> doc = await _listings
            .doc(listingId)
            .get()
            .timeout(const Duration(seconds: 12));
        if (doc.exists && _documentMatchesExpected(doc.data(), expected)) {
          return true;
        }
      } catch (_) {
        // Best-effort verification; continue trying briefly.
      }
      await Future<void>.delayed(Duration(seconds: attempt + 1));
    }
    return false;
  }

  bool _documentMatchesExpected(
    Map<String, dynamic>? data,
    ListingModel expected,
  ) {
    if (data == null) return false;
    return (data['sellerId'] as String?) == expected.sellerId &&
        (data['title'] as String?) == expected.title &&
        ((data['price'] as num?)?.toDouble() ?? 0.0) == expected.price &&
        ((data['quantity'] as num?)?.toDouble() ?? 0.0) == expected.quantity &&
        (data['province'] as String?) == expected.province &&
        (data['amphoe'] as String?) == expected.amphoe &&
        (data['region'] as String?) == expected.region;
  }

  bool _isVisibleInMarketplace(ListingModel listing) {
    if (listing.status == 'active') return true;
    if (listing.status != 'sold') return false;
    final DateTime soldAt = listing.soldAt ?? listing.createdAt ?? DateTime(1970);
    return DateTime.now().difference(soldAt) <= _marketSoldVisibility;
  }
}
