import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/firestore_paths.dart';
import '../models/operations.dart';
import '../models/resident.dart';
import '../models/user_profile.dart';
import 'pg_repository.dart';

typedef PgUser = ({String pgId, String uid});

/// Residents, join requests, staff and global user profiles.
class PeopleRepository {
  PeopleRepository(this._db);

  final FirebaseFirestore _db;

  // ---- residents ------------------------------------------------------

  /// Every membership record in a PG (pending, active and left). Admin only.
  Stream<List<Resident>> watchResidents(String pgId) => _db
      .collection(FirestorePaths.residents(pgId))
      .snapshots()
      .map((snap) => snap.docs.map((d) => Resident.fromDoc(d, pgId)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  /// The signed-in resident's own membership record.
  Stream<Resident?> watchResident(String pgId, String uid) => _db
      .doc(FirestorePaths.resident(pgId, uid))
      .snapshots()
      .map((d) => d.exists ? Resident.fromDoc(d, pgId) : null);

  /// Sends a join request: a pending membership record the PG Admin will
  /// see under Join requests, plus a pointer on the user's own profile so
  /// the app can show "waiting for approval" without reading the PG.
  Future<void> requestToJoin({
    required String pgId,
    required String pgName,
    required String uid,
    required String name,
    required String phone,
    required String sharingType,
    String? note,
  }) {
    final batch = _db.batch();
    batch.set(_db.doc(FirestorePaths.resident(pgId, uid)), {
      'name': name.trim(),
      'phone': phone,
      'sharingType': sharingType,
      'note': (note ?? '').trim().isEmpty ? null : note!.trim(),
      'status': ResidentStatus.pending.name,
      'requestedAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _db.doc(FirestorePaths.user(uid)),
      {
        'phoneNumber': phone,
        'name': name.trim(),
        'pendingJoin': {
          'pgId': pgId,
          'pgName': pgName,
          'requestedAt': FieldValue.serverTimestamp(),
        },
      },
      SetOptions(merge: true),
    );
    return batch.commit();
  }

  /// Withdraws a pending join request.
  Future<void> cancelRequest({required String pgId, required String uid}) {
    final batch = _db.batch();
    batch.delete(_db.doc(FirestorePaths.resident(pgId, uid)));
    batch.set(
      _db.doc(FirestorePaths.user(uid)),
      {'pendingJoin': FieldValue.delete()},
      SetOptions(merge: true),
    );
    return batch.commit();
  }

  // ---- users ----------------------------------------------------------

  Stream<UserProfile?> watchUser(String uid) => _db
      .doc(FirestorePaths.user(uid))
      .snapshots()
      .map((d) => d.exists ? UserProfile.fromDoc(d) : null);

  // ---- staff ----------------------------------------------------------

  Stream<List<StaffMember>> watchStaff(String pgId) => _db
      .collection(FirestorePaths.staff(pgId))
      .snapshots()
      .map((snap) => snap.docs.map(StaffMember.fromDoc).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  Stream<StaffMember?> watchStaffMember(String pgId, String uid) => _db
      .doc(FirestorePaths.staffMember(pgId, uid))
      .snapshots()
      .map((d) => d.exists ? StaffMember.fromDoc(d) : null);

  /// Staff clock in or out of their own shift.
  Future<void> setClockedIn(String pgId, String uid, bool clockedIn) =>
      _db.doc(FirestorePaths.staffMember(pgId, uid)).update({
        'clockedIn': clockedIn,
        'lastClockAt': FieldValue.serverTimestamp(),
      });
}

final peopleRepositoryProvider =
    Provider((ref) => PeopleRepository(ref.watch(firestoreProvider)));

final residentsProvider =
    StreamProvider.autoDispose.family<List<Resident>, String>(
  (ref, pgId) => ref.watch(peopleRepositoryProvider).watchResidents(pgId),
);

final myResidentProvider = StreamProvider.autoDispose.family<Resident?, PgUser>(
  (ref, key) =>
      ref.watch(peopleRepositoryProvider).watchResident(key.pgId, key.uid),
);

final userProfileProvider =
    StreamProvider.autoDispose.family<UserProfile?, String>(
  (ref, uid) => ref.watch(peopleRepositoryProvider).watchUser(uid),
);

final staffProvider =
    StreamProvider.autoDispose.family<List<StaffMember>, String>(
  (ref, pgId) => ref.watch(peopleRepositoryProvider).watchStaff(pgId),
);

final myStaffProvider = StreamProvider.autoDispose.family<StaffMember?, PgUser>(
  (ref, key) =>
      ref.watch(peopleRepositoryProvider).watchStaffMember(key.pgId, key.uid),
);
