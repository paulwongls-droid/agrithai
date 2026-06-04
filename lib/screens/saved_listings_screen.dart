import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import '../services/listing_like_service.dart';
import '../services/listing_service.dart';
import '../widgets/agrithai_brand.dart';
import '../utils/listing_price_display.dart';
import '../widgets/language_menu_button.dart';
import '../widgets/listing_localized_text.dart';
import 'listing_detail_screen.dart';

/// Shows listings the user liked (`users/{uid}/likedListings`).
class SavedListingsScreen extends StatefulWidget {
  const SavedListingsScreen({super.key, required this.userId});

  final String userId;

  @override
  State<SavedListingsScreen> createState() => _SavedListingsScreenState();
}

class _SavedListingsScreenState extends State<SavedListingsScreen> {
  final ListingLikeService _likeService = ListingLikeService();
  final ListingService _listingService = ListingService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: AppColors.white,
        title: BrandedAppBarTitle(AppText.t(context, 'รายการโปรด', 'Saved')),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: LanguageMenuButton(iconColor: AppColors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<String>>(
          stream: _likeService.watchLikedListingIdsOrdered(
            userId: widget.userId,
          ),
          builder: (BuildContext context, AsyncSnapshot<List<String>> snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final List<String> ids = snapshot.data ?? const <String>[];
            if (ids.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    AppText.t(
                      context,
                      'ยังไม่มีประกาศที่ถูกใจ\nกดไอคอนหัวใจในหน้ารายละเอียดเพื่อบันทึก',
                      'Nothing saved yet.\nTap the heart on a listing to save it here.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade700, height: 1.4),
                  ),
                ),
              );
            }

            return FutureBuilder<List<ListingModel?>>(
              key: ValueKey<String>(ids.join('|')),
              future: Future.wait<ListingModel?>(
                ids.map((String id) => _listingService.fetchListingById(id)),
              ),
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<List<ListingModel?>> resolved,
                  ) {
                    if (resolved.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final List<ListingModel> listings =
                        resolved.data?.whereType<ListingModel>().toList() ??
                        const <ListingModel>[];

                    if (listings.isEmpty) {
                      return Center(
                        child: Text(
                          AppText.t(
                            context,
                            'ไม่พบประกาศ (อาจถูกลบแล้ว)',
                            'No listings found (they may have been removed).',
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: listings.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (BuildContext context, int index) {
                        final ListingModel listing = listings[index];
                        final bool isSold = listing.status == 'sold';
                        final String? thumb = listing.images.isNotEmpty
                            ? listing.images.first
                            : null;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ListingDetailScreen(
                                    listingId: listing.listingId,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      width: 88,
                                      height: 88,
                                      child: thumb != null
                                          ? Image.network(
                                              thumb,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) => Container(
                                                color: Colors.grey.shade200,
                                                alignment: Alignment.center,
                                                child: const Icon(
                                                  Icons
                                                      .image_not_supported_outlined,
                                                ),
                                              ),
                                            )
                                          : Container(
                                              color: Colors.grey.shade200,
                                              alignment: Alignment.center,
                                              child: const Icon(
                                                Icons.image_outlined,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        ListingLocalizedTitleText(
                                          listing: listing,
                                          maxLines: 2,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          listingPriceDisplaySubtitle(
                                            context,
                                            listing,
                                          ),
                                          style: const TextStyle(
                                            color: AppColors.primaryGreen,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          provinceLabel(
                                            context,
                                            listing.province,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                        if (isSold)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 6,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.orange.shade50,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                AppText.t(
                                                  context,
                                                  'ขายแล้ว',
                                                  'Sold',
                                                ),
                                                style: TextStyle(
                                                  color: Colors.orange.shade800,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
            );
          },
        ),
      ),
    );
  }
}
