import 'package:flutter/material.dart';

import '../models/listing_model.dart';
import '../services/listing_service.dart';
import 'listing_localized_text.dart';

/// Loads listing title once; falls back to [listingId] if missing.
class AsyncListingTitle extends StatefulWidget {
  const AsyncListingTitle({
    super.key,
    required this.listingId,
    this.style,
    this.maxLines = 2,
  });

  final String listingId;
  final TextStyle? style;
  final int maxLines;

  @override
  State<AsyncListingTitle> createState() => _AsyncListingTitleState();
}

class _AsyncListingTitleState extends State<AsyncListingTitle> {
  final ListingService _listingService = ListingService();
  ListingModel? _listing;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AsyncListingTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listingId != widget.listingId) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _listing = null;
    });
    final ListingModel? listing =
        await _listingService.fetchListingById(widget.listingId);
    if (!mounted) return;
    setState(() {
      _listing = listing;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Text(
        '…',
        style: widget.style,
        maxLines: widget.maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }
    final ListingModel? listing = _listing;
    if (listing != null) {
      return ListingLocalizedTitleText(
        listing: listing,
        style: widget.style,
        maxLines: widget.maxLines,
      );
    }
    return Text(
      widget.listingId,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
