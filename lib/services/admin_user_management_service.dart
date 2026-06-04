import 'dart:developer' as developer;

import 'package:cloud_functions/cloud_functions.dart';

/// Admin-only user management actions (hard block / unblock).
class AdminUserManagementService {
  static const String _region = 'asia-southeast1';

  Future<bool> setUserDisabled({
    required String uid,
    required bool disabled,
    String? reason,
  }) async {
    final String targetUid = uid.trim();
    if (targetUid.isEmpty) return false;

    try {
      final HttpsCallable callable = FirebaseFunctions.instanceFor(
        region: _region,
      ).httpsCallable('setUserDisabled');

      await callable.call(<String, dynamic>{
        'uid': targetUid,
        'disabled': disabled,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });

      return true;
    } on FirebaseFunctionsException catch (e, st) {
      developer.log(
        'AdminUserManagementService: callable failed code=${e.code}',
        name: 'AdminUserManagementService',
        error: e,
        stackTrace: st,
      );
      return false;
    } catch (e, st) {
      developer.log(
        'AdminUserManagementService: $e',
        name: 'AdminUserManagementService',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }
}

