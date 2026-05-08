import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../constants/listing_categories.dart';
import 'listing_price_display.dart';
import '../constants/listing_share_config.dart';
import '../constants/thai_provinces.dart';
import '../l10n/app_text.dart';
import '../models/listing_model.dart';

class ListingShare {
  ListingShare._();

  static String _shareSubject(ListingModel listing) {
    return 'AgriThai: ${listing.title}';
  }

  static String _shareText(BuildContext context, ListingModel listing) {
    final String deep = ListingShareConfig.listingDeepLink(listing.listingId);
    final String? web = ListingShareConfig.listingHttpsUrl(listing.listingId);
    final String play = ListingShareConfig.playStoreUrl();
    final String ios = ListingShareConfig.iosAppStoreUrl.trim();

    final StringBuffer buf = StringBuffer()
      ..writeln('AgriThai: ${listing.title}')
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

  static Future<File?> _downloadListingImage(String url) async {
    if (kIsWeb) return null;
    try {
      final http.Response r = await http.get(Uri.parse(url));
      if (r.statusCode != 200) return null;
      final Directory dir = await getTemporaryDirectory();
      final File file = File(
        '${dir.path}/agrithai_share_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await file.writeAsBytes(r.bodyBytes);
      return file;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _shareTextOnly(ListingModel listing, String text) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: _shareSubject(listing),
      ),
    );
  }

  static Future<void> _shareWithImageFile(
    ListingModel listing,
    String text,
    File imageFile,
  ) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: _shareSubject(listing),
        files: <XFile>[XFile(imageFile.path, mimeType: 'image/jpeg')],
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
                  await _shareTextOnly(listing, text);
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
                  final File? file =
                      await _downloadListingImage(listing.images.first);
                  if (file == null) {
                    if (context.mounted) {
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
                    }
                    await _shareTextOnly(listing, text);
                    return;
                  }
                  await _shareWithImageFile(listing, text, file);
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
      await _shareTextOnly(listing, text);
      return;
    }

    if (!context.mounted) return;
    await _openShareOptionsSheet(context, listing, text);
  }
}
