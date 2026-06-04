import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../constants/feature_flags.dart';
import '../l10n/app_text.dart';

class _BuyerProfile {
  const _BuyerProfile({
    required this.displayName,
    required this.rating,
    required this.ratingCount,
  });

  final String displayName;
  final double rating;
  final int ratingCount;
}

/// Loads [users]/{[buyerId]} once for display name and marketplace rating.
///
/// [roleLabelThai] / [roleLabelEnglish] prefix the name (e.g. ผู้ซื้อ/Buyer or ผู้ขาย/Seller).
class AsyncBuyerSummary extends StatefulWidget {
  const AsyncBuyerSummary({
    super.key,
    required this.buyerId,
    this.starSize = 16,
    this.roleLabelThai,
    this.roleLabelEnglish,
  });

  final String buyerId;
  final double starSize;
  final String? roleLabelThai;
  final String? roleLabelEnglish;

  @override
  State<AsyncBuyerSummary> createState() => _AsyncBuyerSummaryState();
}

class _AsyncBuyerSummaryState extends State<AsyncBuyerSummary> {
  late Future<_BuyerProfile?> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch(widget.buyerId);
  }

  @override
  void didUpdateWidget(covariant AsyncBuyerSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.buyerId != widget.buyerId) {
      _future = _fetch(widget.buyerId);
    }
  }

  static Future<_BuyerProfile?> _fetch(String rawId) async {
    final String id = rawId.trim();
    if (id.isEmpty) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> doc = await FirebaseFirestore
          .instance
          .collection('users')
          .doc(id)
          .get();
      if (!doc.exists) {
        return const _BuyerProfile(
          displayName: '',
          rating: 0,
          ratingCount: 0,
        );
      }
      final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
      return _BuyerProfile(
        displayName: (data['displayName'] as String?)?.trim() ?? '',
        rating: (data['rating'] as num?)?.toDouble() ?? 0,
        ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String roleTh = widget.roleLabelThai ?? 'ผู้ซื้อ';
    final String roleEn = widget.roleLabelEnglish ?? 'Buyer';
    final String id = widget.buyerId.trim();
    if (id.isEmpty) {
      return Text(
        AppText.t(context, '$roleTh: —', '$roleEn: —'),
        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
      );
    }

    return FutureBuilder<_BuyerProfile?>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_BuyerProfile?> snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.grey.shade600,
              ),
            ),
          );
        }
        final _BuyerProfile? p = snap.data;
        final String name = p != null && p.displayName.isNotEmpty
            ? p.displayName
            : id;
        final double rating = p?.rating ?? 0;
        final int ratingCount = p?.ratingCount ?? 0;
        final String ratingCaption = ratingCount > 0
            ? '${rating.toStringAsFixed(1)} (${AppText.t(context, '$ratingCount รีวิว', '$ratingCount reviews')})'
            : '${rating.toStringAsFixed(1)} (${AppText.t(context, 'ยังไม่มีรีวิว', 'No reviews yet')})';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              AppText.t(context, '$roleTh: $name', '$roleEn: $name'),
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (AppFeatureFlags.ratingsEnabled) ...<Widget>[
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.star_rounded,
                    size: widget.starSize,
                    color: Colors.amber,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      ratingCaption,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
