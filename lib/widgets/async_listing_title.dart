import 'package:flutter/material.dart';

import '../models/listing_model.dart';
import '../services/listing_service.dart';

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
  String? _title;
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
      _title = null;
    });
    final ListingModel? listing =
        await _listingService.fetchListingById(widget.listingId);
    if (!mounted) return;
    setState(() {
      _title = listing?.title;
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
    final String trimmed = _title?.trim() ?? '';
    final String text =
        trimmed.isNotEmpty ? trimmed : widget.listingId;
    return Text(
      text,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
