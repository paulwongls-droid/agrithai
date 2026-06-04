import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'listing_share_image_stub.dart'
    if (dart.library.io) 'listing_share_image_io.dart' as share_image;

import '../constants/listing_categories.dart';
import 'listing_price_display.dart';
import '../constants/listing_share_config.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';
import 'listing_localized_copy.dart';

class ListingShare {
  ListingShare._();

  static String _shareSubject(BuildContext context, ListingModel listing) {
    final String title =
        resolveListingTitleForDisplay(listing, context).text.trim();
    final String line =
        title.isNotEmpty ? title : listing.title.trim();
    return 'AgriThai: ${line.isNotEmpty ? line : listing.listingId}';
  }

  static String _shareText(BuildContext context, ListingModel listing) {
    final String title =
        resolveListingTitleForDisplay(listing, context).text.trim();
    final String titleLine =
        title.isNotEmpty ? title : listing.title.trim();

    final String deep = ListingShareConfig.listingDeepLink(listing.listingId);
    final String? web = ListingShareConfig.listingHttpsUrl(listing.listingId);
    final String play = ListingShareConfig.playStoreUrl();
    final String ios = ListingShareConfig.iosAppStoreUrl.trim();

    final StringBuffer buf = StringBuffer()
      ..writeln(
        'AgriThai: ${titleLine.isNotEmpty ? titleLine : listing.listingId}',
      )
      ..writeln(
        '${AppText.t(context, 'ราคา', 'Price')} ${listingPriceDisplaySubtitle(context, listing)}',
      )
      ..writeln(
        '${AppText.t(context, 'จำนวน', 'Quantity')} ${listing.quantity} ${quantityUnitLabel(context, listing.quantityUnit)}',
      )
      ..writeln(
        '${AppText.t(context, 'พื้นที่', 'Location')} ${provinceLabel(context, listing.province)} ${amphoeLabel(context, listing.amphoe, province: listing.province)}',
      )
      ..writeln(
        '${AppText.t(context, 'ผู้ขาย', 'Seller')} ${listing.sellerName}',
      )
      ..writeln()
      ..writeln('${AppText.t(context, 'เปิดในแอป', 'Open in app')}: $deep');
    if (web != null) {
      buf.writeln(
        '${AppText.t(context, 'ลิงก์', 'Link')}: $web',
      );
    }
    buf
      ..writeln()
      ..writeln(
        '${AppText.t(context, 'ดาวน์โหลด AgriThai', 'Get AgriThai')}:',
      )
      ..writeln(play);
    if (ios.isNotEmpty) {
      buf.writeln(ios);
    }
    return buf.toString();
  }

  static Future<void> _shareTextOnly(
    BuildContext context,
    ListingModel listing,
    String text,
  ) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: _shareSubject(context, listing),
      ),
    );
  }

  static Future<void> _shareWithImageFile(
    BuildContext context,
    ListingModel listing,
    String text,
    XFile imageFile,
  ) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: _shareSubject(context, listing),
        files: <XFile>[imageFile],
      ),
    );
  }

  static Future<void> _openShareOptionsSheet(
    BuildContext context,
    ListingModel listing,
    String text,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.link_outlined),
                title: Text(
                  AppText.t(
                    sheetContext,
                    'แชร์ลิงก์และรายละเอียด',
                    'Share link & details',
                  ),
                ),
                subtitle: Text(
                  AppText.t(
                    sheetContext,
                    'แนะนำ — ใช้ได้กับแอปส่งข้อความทั่วไป',
                    'Recommended — works with most apps',
                  ),
                ),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await _shareTextOnly(sheetContext, listing, text);
                },
              ),
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(
                  AppText.t(
                    sheetContext,
                    'แชร์พร้อมรูปภาพ',
                    'Share with photo',
                  ),
                ),
                subtitle: Text(
                  AppText.t(
                    sheetContext,
                    'บางแอปอาจส่งเฉพาะรูป ไม่รวมข้อความ',
                    'Some apps may send only the image, not the text',
                  ),
                ),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  if (!context.mounted) return;
                  final XFile? file = await share_image
                      .downloadListingImageForShare(listing.images.first);
                  if (!context.mounted) return;
                  if (file == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppText.t(
                            context,
                            'โหลดรูปไม่สำเร็จ แชร์เฉพาะข้อความแทน',
                            'Could not load image. Sharing text only.',
                          ),
                        ),
                      ),
                    );
                    await _shareTextOnly(context, listing, text);
                    return;
                  }
                  await _shareWithImageFile(context, listing, text, file);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  static Future<void> shareListing(
    BuildContext context,
    ListingModel listing,
  ) async {
    final String text = _shareText(context, listing);
    final bool canOfferPhoto = !kIsWeb && listing.images.isNotEmpty;

    if (!canOfferPhoto) {
      await _shareTextOnly(context, listing, text);
      return;
    }

    if (!context.mounted) return;
    await _openShareOptionsSheet(context, listing, text);
  }
}
