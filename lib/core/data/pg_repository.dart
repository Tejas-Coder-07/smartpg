import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_mode.dart';
import '../constants/firestore_paths.dart';
import '../demo/demo_backend.dart';
import '../models/pg.dart';

/// The database every repository reads and writes. In demo mode it's the
/// in-memory one with the sample PG; otherwise the real Firestore.
final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => kDemoMode ? DemoBackend.instance.db : FirebaseFirestore.instance,
);

/// PG metadata: the tenant root document and the public directory.
class PgRepository {
  PgRepository(this._db);

  final FirebaseFirestore _db;

  /// A single PG's metadata, or null if it doesn't exist.
  Stream<Pg?> watchPg(String pgId) => _db
      .doc(FirestorePaths.pg(pgId))
      .snapshots()
      .map((doc) => doc.exists ? Pg.fromDoc(doc) : null);

  /// Every PG on the platform. Only a Super Admin passes the rules for this.
  Stream<List<Pg>> watchAllPgs() => _db
      .collection(FirestorePaths.pgs)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(Pg.fromDoc).toList());

  /// Searchable PG cards. Any signed-in user may read these.
  Stream<List<PgListing>> watchDirectory() => _db
      .collection(FirestorePaths.pgDirectory)
      .orderBy('name')
      .snapshots()
      .map((snap) => snap.docs.map(PgListing.fromDoc).toList());

  Future<void> updateDetails(
    String pgId, {
    required String name,
    required String address,
    String? upiId,
  }) =>
      _db.doc(FirestorePaths.pg(pgId)).update({
        'name': name.trim(),
        'address': address.trim(),
        'upiId': (upiId ?? '').trim().isEmpty ? null : upiId!.trim(),
      });

  Future<void> updateRents(String pgId, Map<String, double> rentBySharing) =>
      _db.doc(FirestorePaths.pg(pgId)).update({'rentBySharing': rentBySharing});

  Future<void> updateAddons(String pgId, List<Addon> addons) =>
      _db.doc(FirestorePaths.pg(pgId)).update({
        'addons': addons.map((a) => a.toMap()).toList(),
      });

  /// Super Admin only (rules enforce it).
  Future<void> updateSubscription(
    String pgId, {
    required SubscriptionPlan plan,
    required SubscriptionStatus status,
  }) =>
      _db.doc(FirestorePaths.pg(pgId)).update({
        'subscriptionPlan': plan.name,
        'subscriptionStatus': status.name,
      });
}

final pgRepositoryProvider =
    Provider((ref) => PgRepository(ref.watch(firestoreProvider)));

final pgProvider = StreamProvider.autoDispose.family<Pg?, String>(
  (ref, pgId) => ref.watch(pgRepositoryProvider).watchPg(pgId),
);

final allPgsProvider = StreamProvider.autoDispose<List<Pg>>(
  (ref) => ref.watch(pgRepositoryProvider).watchAllPgs(),
);

final directoryProvider = StreamProvider.autoDispose<List<PgListing>>(
  (ref) => ref.watch(pgRepositoryProvider).watchDirectory(),
);
