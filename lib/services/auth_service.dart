import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';

/// Maps [FirebaseAuthException] codes to user-facing Thai messages.
String firebaseAuthMessageTh(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-phone-number':
      return 'รูปแบบเบอร์โทรศัพท์ไม่ถูกต้อง';
    case 'missing-phone-number':
      return 'กรุณากรอกเบอร์โทรศัพท์';
    case 'missing-client-identifier':
      return kIsWeb
          ? 'การยืนยันเว็บไม่ครบ (ตรวจสอบ reCAPTCHA และโดเมนใน Firebase Console)'
          : 'การยืนยันแอปไม่ครบ (เช่น SHA-1 ของแอปใน Firebase Console) กรุณาตรวจสอบการตั้งค่า';
    case 'quota-exceeded':
      return 'ขออภัย ระบบส่งรหัสเกินขีดจำกัดชั่วคราว กรุณาลองใหม่ภายหลัง';
    case 'too-many-requests':
      return 'มีการขอรหัสบ่อยเกินไป กรุณารอสักครู่แล้วลองใหม่';
    case 'invalid-verification-code':
    case 'invalid-verification-id':
      return 'รหัส OTP ไม่ถูกต้อง กรุณาตรวจสอบและลองใหม่';
    case 'session-expired':
      return 'รหัสยืนยันหมดอายุแล้ว กรุณาขอรหัส OTP ใหม่';
    case 'credential-already-in-use':
      return 'บัญชีนี้ถูกใช้งานแล้ว';
    case 'network-request-failed':
      return 'เครือข่ายมีปัญหา กรุณาตรวจสอบการเชื่อมต่อ';
    case 'user-disabled':
      return 'บัญชีนี้ถูกระงับการใช้งาน';
    case 'operation-not-allowed':
      return 'การเข้าสู่ระบบด้วยเบอร์โทรยังไม่เปิดใช้งานในระบบ';
    case 'invalid-app-credential':
    case 'app-not-authorized':
      return kIsWeb
          ? 'โดเมนเว็บยังไม่ได้รับอนุญาตใน Firebase (เพิ่ม agrithai-4a10a.web.app ใน Authorized domains)'
          : 'แอปยังไม่ได้ลงทะเบียนกับ Firebase ถูกต้อง (ตรวจสอบ SHA-1/กุญแจแอป)';
    case 'captcha-check-failed':
      return 'ยืนยัน reCAPTCHA ไม่สำเร็จ กรุณาลองใหม่';
    case 'internal-error':
      return 'เซิร์ฟเวอร์ยืนยันเบอร์มีปัญหา กรุณาลองใหม่หรือตรวจการตั้งค่า Firebase';
    default:
      return e.message?.trim().isNotEmpty == true
          ? e.message!.trim()
          : 'เกิดข้อผิดพลาด กรุณาลองใหม่';
  }
}

/// Phone sign-in session returned by [AuthService.sendOtp].
class PhoneSignInSession {
  const PhoneSignInSession._({
    this.verificationId,
    this.confirmationResult,
  });

  final String? verificationId;
  final ConfirmationResult? confirmationResult;

  bool get isWebFlow => confirmationResult != null;
}

class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  static const Duration _firestoreTimeout = Duration(seconds: 45);

  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Sends SMS / starts phone verification.
  ///
  /// On web, pass [recaptchaVerifier] (bound to `#recaptcha-container` in
  /// `web/index.html`). Returns [PhoneSignInSession] with either a
  /// [verificationId] (mobile) or [ConfirmationResult] (web).
  Future<PhoneSignInSession?> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(FirebaseAuthException error) onVerificationFailed,
    RecaptchaVerifier? recaptchaVerifier,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    if (kIsWeb) {
      try {
        final ConfirmationResult result = await _auth.signInWithPhoneNumber(
          phoneNumber,
          recaptchaVerifier,
        );
        onCodeSent('web', null);
        return PhoneSignInSession._(confirmationResult: result);
      } on FirebaseAuthException catch (error) {
        onVerificationFailed(error);
        return null;
      } catch (_) {
        return null;
      }
    }

    final Completer<String?> done = Completer<String?>();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: timeout,
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            await _auth.signInWithCredential(credential);
          } catch (_) {}
          if (!done.isCompleted) {
            done.complete(null);
          }
        },
        verificationFailed: (FirebaseAuthException error) {
          onVerificationFailed(error);
          if (!done.isCompleted) {
            done.complete(null);
          }
        },
        codeSent: (String id, int? resendToken) {
          onCodeSent(id, resendToken);
          if (!done.isCompleted) {
            done.complete(id);
          }
        },
        codeAutoRetrievalTimeout: (String id) {
          if (!done.isCompleted) {
            done.complete(id);
          }
        },
      );
    } catch (_) {
      if (!done.isCompleted) {
        done.complete(null);
      }
    }

    String? verificationId;
    try {
      verificationId = await done.future.timeout(
        timeout + const Duration(seconds: 15),
        onTimeout: () => null,
      );
    } catch (_) {
      verificationId = null;
    }

    if (verificationId == null) return null;
    return PhoneSignInSession._(verificationId: verificationId);
  }

  Future<UserCredential?> verifyOtp({
    required String verificationId,
    required String smsCode,
    ConfirmationResult? confirmationResult,
  }) async {
    try {
      if (confirmationResult != null) {
        return await confirmationResult.confirm(smsCode);
      }
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      return await _auth.signInWithCredential(credential);
    } on FirebaseAuthException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {
      return;
    }
  }

  Future<UserModel?> getCurrentUser() async {
    try {
      final current = _auth.currentUser;
      if (current == null) return null;

      final doc = await _firestore
          .collection('users')
          .doc(current.uid)
          .get()
          .timeout(_firestoreTimeout);
      if (!doc.exists) return null;
      return UserModel.fromDocument(doc);
    } catch (_) {
      return null;
    }
  }

  Future<bool?> createUserProfile(UserModel user) async {
    try {
      final Map<String, dynamic> payload = <String, dynamic>{
        ...user.toMap(),
        // Default seller reputation fields for listing detail UI.
        'rating': 0.0,
        'ratingCount': 0,
        'ratingSum': 0.0,
      };
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(payload)
          .timeout(_firestoreTimeout);
      return true;
    } catch (_) {
      return null;
    }
  }

  Future<bool?> updateUserProfile(UserModel user) async {
    try {
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(user.toMap(), SetOptions(merge: true))
          .timeout(_firestoreTimeout);
      return true;
    } catch (_) {
      return null;
    }
  }

  /// Adds one new rating score to seller aggregates.
  ///
  /// Intended to be called after a review is submitted.
  /// Keeps denormalized fields in `users/{sellerId}`:
  /// - `rating` (average)
  /// - `ratingCount` (number of ratings)
  /// - `ratingSum` (sum of all rating scores)
  Future<bool?> addSellerRating({
    required String sellerId,
    required double score,
  }) async {
    if (sellerId.trim().isEmpty) return null;
    if (score < 0 || score > 5) return null;

    try {
      final DocumentReference<Map<String, dynamic>> userRef = _firestore
          .collection('users')
          .doc(sellerId);

      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userRef);
        final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};

        final int currentCount = (data['ratingCount'] as num?)?.toInt() ?? 0;
        final double currentAverage =
            (data['rating'] as num?)?.toDouble() ?? 0.0;
        final double currentSum =
            (data['ratingSum'] as num?)?.toDouble() ??
            (currentAverage * currentCount);

        final int nextCount = currentCount + 1;
        final double nextSum = currentSum + score;
        final double nextAverage = nextCount > 0 ? nextSum / nextCount : 0.0;

        transaction.set(userRef, <String, dynamic>{
          'rating': nextAverage,
          'ratingCount': nextCount,
          'ratingSum': nextSum,
          'ratingUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

      return true;
    } catch (_) {
      return null;
    }
  }

  /// Replaces an existing review score with a new score.
  ///
  /// Use this when a reviewer edits their review.
  Future<bool?> editSellerRating({
    required String sellerId,
    required double oldScore,
    required double newScore,
  }) async {
    if (sellerId.trim().isEmpty) return null;
    if (oldScore < 0 || oldScore > 5 || newScore < 0 || newScore > 5) {
      return null;
    }

    try {
      final DocumentReference<Map<String, dynamic>> userRef = _firestore
          .collection('users')
          .doc(sellerId);

      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userRef);
        final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};

        final int currentCount = (data['ratingCount'] as num?)?.toInt() ?? 0;
        final double currentAverage =
            (data['rating'] as num?)?.toDouble() ?? 0.0;
        final double currentSum =
            (data['ratingSum'] as num?)?.toDouble() ??
            (currentAverage * currentCount);

        if (currentCount <= 0) {
          transaction.set(userRef, <String, dynamic>{
            'rating': 0.0,
            'ratingCount': 0,
            'ratingSum': 0.0,
            'ratingUpdatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          return;
        }

        final double nextSum = (currentSum - oldScore + newScore).clamp(
          0.0,
          double.infinity,
        );
        final double nextAverage = nextSum / currentCount;

        transaction.set(userRef, <String, dynamic>{
          'rating': nextAverage,
          'ratingCount': currentCount,
          'ratingSum': nextSum,
          'ratingUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

      return true;
    } catch (_) {
      return null;
    }
  }

  /// Removes one review score from seller aggregates.
  ///
  /// Use this when a review is deleted or moderated away.
  Future<bool?> deleteSellerRating({
    required String sellerId,
    required double oldScore,
  }) async {
    if (sellerId.trim().isEmpty) return null;
    if (oldScore < 0 || oldScore > 5) return null;

    try {
      final DocumentReference<Map<String, dynamic>> userRef = _firestore
          .collection('users')
          .doc(sellerId);

      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(userRef);
        final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};

        final int currentCount = (data['ratingCount'] as num?)?.toInt() ?? 0;
        final double currentAverage =
            (data['rating'] as num?)?.toDouble() ?? 0.0;
        final double currentSum =
            (data['ratingSum'] as num?)?.toDouble() ??
            (currentAverage * currentCount);

        if (currentCount <= 1) {
          transaction.set(userRef, <String, dynamic>{
            'rating': 0.0,
            'ratingCount': 0,
            'ratingSum': 0.0,
            'ratingUpdatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          return;
        }

        final int nextCount = currentCount - 1;
        final double nextSum = (currentSum - oldScore).clamp(
          0.0,
          double.infinity,
        );
        final double nextAverage = nextCount > 0 ? nextSum / nextCount : 0.0;

        transaction.set(userRef, <String, dynamic>{
          'rating': nextAverage,
          'ratingCount': nextCount,
          'ratingSum': nextSum,
          'ratingUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

      return true;
    } catch (_) {
      return null;
    }
  }
}
