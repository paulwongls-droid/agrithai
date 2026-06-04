import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Downloads a listing image for share sheet attachment (mobile/desktop only).
Future<XFile?> downloadListingImageForShare(String url) async {
  try {
    final http.Response r = await http.get(Uri.parse(url));
    if (r.statusCode != 200) return null;
    final Directory dir = await getTemporaryDirectory();
    final File file = File(
      '${dir.path}/agrithai_share_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await file.writeAsBytes(r.bodyBytes);
    return XFile(file.path, mimeType: 'image/jpeg');
  } catch (_) {
    return null;
  }
}
