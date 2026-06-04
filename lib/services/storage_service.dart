import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage;
  String? _lastUploadErrorDetail;

  /// Caps how long uploads may block the UI before failing fast (rules, DNS, offline).
  static const Duration _uploadTimeout = Duration(seconds: 90);
  static const Duration _downloadUrlTimeout = Duration(seconds: 30);

  StorageService({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  String? get lastUploadErrorDetail => _lastUploadErrorDetail;

  Future<String?> uploadListingImageBytes(
    Uint8List image,
    String listingId, {
    String extension = 'jpg',
  }) async {
    _lastUploadErrorDetail = null;
    try {
      final String safeExt =
          extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      final String ext = safeExt.isNotEmpty && safeExt.length <= 5
          ? safeExt
          : 'jpg';
      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}.$ext';
      final path = 'listings/$listingId/$fileName';
      final ref = _storage.ref().child(path);

      final String contentType = switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'heic' => 'image/heic',
        'heif' => 'image/heic',
        _ => 'image/jpeg',
      };

      await ref
          .putData(image, SettableMetadata(contentType: contentType))
          .timeout(_uploadTimeout);
      return await ref.getDownloadURL().timeout(_downloadUrlTimeout);
    } catch (error) {
      _lastUploadErrorDetail = _describeStorageError(error);
      return null;
    }
  }

  Future<String?> uploadProfileImageBytes(
    Uint8List image,
    String uid, {
    String extension = 'jpg',
  }) async {
    _lastUploadErrorDetail = null;
    try {
      final String safeExt =
          extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      final String ext = safeExt.isNotEmpty && safeExt.length <= 5
          ? safeExt
          : 'jpg';
      final String fileName =
          '${DateTime.now().millisecondsSinceEpoch}.$ext';
      final path = 'profiles/$uid/$fileName';
      final ref = _storage.ref().child(path);

      final String contentType = switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'heic' => 'image/heic',
        'heif' => 'image/heic',
        _ => 'image/jpeg',
      };

      await ref
          .putData(image, SettableMetadata(contentType: contentType))
          .timeout(_uploadTimeout);
      return await ref.getDownloadURL().timeout(_downloadUrlTimeout);
    } catch (error) {
      _lastUploadErrorDetail = _describeStorageError(error);
      return null;
    }
  }

  Future<bool?> deleteImage(String imageUrl) async {
    try {
      final ref = _storage.refFromURL(imageUrl);
      await ref.delete();
      return true;
    } catch (_) {
      return null;
    }
  }

  String _describeStorageError(Object error) {
    if (error is TimeoutException) {
      return 'Upload timed out. Please check your network and try again.';
    }
    if (error is FirebaseException) {
      final String code = error.code.trim().toLowerCase();
      final String reason = switch (code) {
        'unauthorized' =>
          'Permission denied by Firebase Storage rules.',
        'unauthenticated' => 'You are not signed in.',
        'quota-exceeded' => 'Firebase Storage quota exceeded.',
        'retry-limit-exceeded' =>
          'Upload retry limit exceeded. Please retry shortly.',
        'canceled' => 'Upload was canceled.',
        'invalid-checksum' => 'Upload integrity check failed.',
        'object-not-found' => 'Uploaded file was not found in bucket.',
        'bucket-not-found' => 'Firebase Storage bucket not found.',
        'project-not-found' => 'Firebase project not found.',
        _ => error.message?.trim().isNotEmpty == true
            ? error.message!.trim()
            : 'Unknown Firebase Storage error.',
      };
      return '[$code] $reason';
    }
    return error.toString();
  }
}
