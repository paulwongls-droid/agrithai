import 'dart:async';
import 'dart:developer' as developer;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../models/listing_model.dart';

/// Calls Cloud Functions to fill [ListingModel.titleTranslated] /
/// [ListingModel.descriptionTranslated] after save.
class ListingTranslationService {
  ListingTranslationService._();

  static const String _region = 'asia-southeast1';

  /// Earliest time another backfill may be scheduled for a listing id (retries
  /// after transient failures; avoids hammering the callable every frame).
  static final Map<String, DateTime> _nextBackfillAllowedAt =
      <String, DateTime>{};

  static const Duration _backfillCooldown = Duration(seconds: 30);

  /// When Firestore is missing machine translations, queues a callable for
  /// [listing.listingId] so marketplace cards and search update after the sync.
  /// No-op for guests or when translations already exist.
  static void scheduleBackfillIfTranslationsMissing(ListingModel listing) {
    final bool needsTitle = listing.title.trim().isNotEmpty &&
        listing.titleTranslated.trim().isEmpty;
    final bool needsDesc = listing.description.trim().isNotEmpty &&
        listing.descriptionTranslated.trim().isEmpty;
    if (!needsTitle && !needsDesc) {
      return;
    }
    if (FirebaseAuth.instance.currentUser == null) {
      if (kDebugMode) {
        developer.log(
          'ListingTranslationService: skip backfill (not signed in)',
          name: 'ListingTranslationService',
        );
      }
      return;
    }
    final String id = listing.listingId.trim();
    if (id.isEmpty) {
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime? notBefore = _nextBackfillAllowedAt[id];
    if (notBefore != null && now.isBefore(notBefore)) {
      return;
    }
    _nextBackfillAllowedAt[id] = now.add(_backfillCooldown);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      unawaited(requestSyncAfterSave(id));
    });
  }

  /// Best-effort; failures are logged and ignored so posting still succeeds.
  static Future<void> requestSyncAfterSave(String listingId) async {
    final String id = listingId.trim();
    if (id.isEmpty) return;
    try {
      final HttpsCallable callable = FirebaseFunctions.instanceFor(
        region: _region,
      ).httpsCallable('syncListingTranslations');
      await callable
          .call(<String, dynamic>{'listingId': id})
          .timeout(const Duration(seconds: 90));
    } on FirebaseFunctionsException catch (e, st) {
      developer.log(
        'ListingTranslationService: callable failed code=${e.code}',
        name: 'ListingTranslationService',
        error: e,
        stackTrace: st,
      );
    } catch (e, st) {
      developer.log(
        'ListingTranslationService: $e',
        name: 'ListingTranslationService',
        error: e,
        stackTrace: st,
      );
    }
  }
}
