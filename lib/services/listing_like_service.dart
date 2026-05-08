import 'package:cloud_firestore/cloud_firestore.dart';

/// Per-user saved listings under `users/{uid}/likedListings/{listingId}`.
class ListingLikeService {
  ListingLikeService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static DateTime? _likedAtFromData(Map<String, dynamic>? data) {
    if (data == null) return null;
    final dynamic raw = data['likedAt'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return null;
  }

  /// Document ids newest-first using optional `likedAt` on each doc.
  Stream<List<String>> watchLikedListingIdsOrdered({required String userId}) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('likedListings')
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs =
              snapshot.docs.toList();
          docs.sort(
            (QueryDocumentSnapshot<Map<String, dynamic>> a,
                QueryDocumentSnapshot<Map<String, dynamic>> b,) {
              final DateTime? ta = _likedAtFromData(a.data());
              final DateTime? tb = _likedAtFromData(b.data());
              return (tb ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
                ta ?? DateTime.fromMillisecondsSinceEpoch(0),
              );
            },
          );
          return docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) => d.id).toList();
        });
  }

  Stream<bool> watchLiked({
    required String userId,
    required String listingId,
  }) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('likedListings')
        .doc(listingId)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> doc) => doc.exists);
  }

  Future<void> setLiked({
    required String userId,
    required String listingId,
    required bool liked,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref = _firestore
        .collection('users')
        .doc(userId)
        .collection('likedListings')
        .doc(listingId);
    if (liked) {
      await ref.set(<String, dynamic>{
        'likedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }
}
