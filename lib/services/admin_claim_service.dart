import 'package:firebase_auth/firebase_auth.dart';

/// Returns whether the signed-in user has Firebase Auth custom claim `admin: true`.
///
/// Set claims with the Firebase Admin SDK (one-time per admin UID), e.g. Node:
/// `admin.auth().setCustomUserClaims(uid, { admin: true });`
class AdminClaimService {
  AdminClaimService({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  Future<bool> userIsSupportAdmin({bool forceRefresh = false}) async {
    final User? user = _auth.currentUser;
    if (user == null) return false;
    final IdTokenResult token = await user.getIdTokenResult(forceRefresh);
    final Object? raw = token.claims?['admin'];
    return raw == true;
  }
}
