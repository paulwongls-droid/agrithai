import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Longest side for listing photos (keeps aspect ratio). Good for clear grid/detail on phones.
const int kListingPhotoMaxLongEdge = 1600;

/// JPEG quality for listing uploads (balance size vs clarity).
const int kListingJpegQuality = 85;

/// Square avatar max edge after center crop (sharp in UI, small upload).
const int kProfileAvatarMaxEdge = 960;

/// JPEG quality for profile avatar.
const int kProfileJpegQuality = 86;

/// Heavy decode/resize runs off the UI isolate.
Uint8List? _profileAvatarBytes(Uint8List bytes) {
  try {
    final img.Image? decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    final int side = decoded.width < decoded.height
        ? decoded.width
        : decoded.height;
    final int offsetX = (decoded.width - side) ~/ 2;
    final int offsetY = (decoded.height - side) ~/ 2;

    final img.Image cropped = img.copyCrop(
      decoded,
      x: offsetX,
      y: offsetY,
      width: side,
      height: side,
    );
    final img.Image resized = img.copyResize(
      cropped,
      width: kProfileAvatarMaxEdge,
      height: kProfileAvatarMaxEdge,
      interpolation: img.Interpolation.average,
    );
    return Uint8List.fromList(
      img.encodeJpg(resized, quality: kProfileJpegQuality),
    );
  } catch (_) {
    return null;
  }
}

Uint8List? _listingPhotoBytes(Uint8List bytes) {
  try {
    final img.Image? decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    final int w = decoded.width;
    final int h = decoded.height;
    img.Image out = decoded;

    if (w >= h) {
      if (w > kListingPhotoMaxLongEdge) {
        out = img.copyResize(
          decoded,
          width: kListingPhotoMaxLongEdge,
          interpolation: img.Interpolation.linear,
        );
      }
    } else {
      if (h > kListingPhotoMaxLongEdge) {
        out = img.copyResize(
          decoded,
          height: kListingPhotoMaxLongEdge,
          interpolation: img.Interpolation.linear,
        );
      }
    }
    return Uint8List.fromList(img.encodeJpg(out, quality: kListingJpegQuality));
  } catch (_) {
    return null;
  }
}

Future<File> _writeTempJpg(Uint8List data, String prefix) async {
  final String path =
      '${Directory.systemTemp.path}/${prefix}_${DateTime.now().millisecondsSinceEpoch}.jpg';
  final File file = File(path);
  await file.writeAsBytes(data, flush: true);
  return file;
}

/// Center square crop + resize + JPEG. Use before [StorageService.uploadProfileImage].
Future<File?> preprocessProfileAvatar(File source) async {
  try {
    final Uint8List bytes = await source.readAsBytes();
    final Uint8List? out = await compute(_profileAvatarBytes, bytes);
    if (out == null || out.isEmpty) return null;
    return _writeTempJpg(out, 'profile_prep');
  } catch (_) {
    return null;
  }
}

/// Resize by long edge + JPEG. Use before [StorageService.uploadListingImage].
/// Returns [source] unchanged if preprocessing fails.
Future<File> preprocessListingPhoto(File source) async {
  try {
    final Uint8List bytes = await source.readAsBytes();
    final Uint8List? out = await compute(_listingPhotoBytes, bytes);
    if (out == null || out.isEmpty) return source;
    return _writeTempJpg(out, 'listing_prep');
  } catch (_) {
    return source;
  }
}
