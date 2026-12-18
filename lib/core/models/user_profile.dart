import 'package:cloud_firestore/cloud_firestore.dart';

import 'read_helpers.dart';

/// A join request the user has sent and is waiting on.
class PendingJoin {
  const PendingJoin({
    required this.pgId,
    required this.pgName,
    required this.requestedAt,
  });

  final String pgId;
  final String pgName;
  final DateTime requestedAt;
}

/// Lives at /users/{uid} — independent of any single PG, so a resident's
/// name, photo and rating history can follow them if they move to a
/// different PG (PRD Section 3: residents keep a global profile).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.phoneNumber,
    this.name,
    this.photoUrl,
    this.pendingJoin,
  });

  final String uid;
  final String phoneNumber;
  final String? name;
  final String? photoUrl;
  final PendingJoin? pendingJoin;

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    final pending = readMap(data['pendingJoin']);
    final pendingPg = readOptString(pending['pgId']);
    return UserProfile(
      uid: doc.id,
      phoneNumber: readString(data['phoneNumber']),
      name: readOptString(data['name']),
      photoUrl: readOptString(data['photoUrl']),
      pendingJoin: pendingPg == null
          ? null
          : PendingJoin(
              pgId: pendingPg,
              pgName: readString(pending['pgName'], 'your PG'),
              requestedAt: readTime(pending['requestedAt']) ?? DateTime.now(),
            ),
    );
  }
}
