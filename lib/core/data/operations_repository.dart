import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/firestore_paths.dart';
import '../models/operations.dart';
import '../models/ticket.dart';
import 'pg_repository.dart';

typedef PgKey = ({String pgId, String uid});
typedef PgDay = ({String pgId, String day});

/// Day-to-day running of a PG: tickets, meals, amenities, notices and the
/// entry/exit log. Lists are sorted on the client so none of these queries
/// needs a composite index.
class OperationsRepository {
  OperationsRepository(this._db);

  final FirebaseFirestore _db;

  // ---- tickets --------------------------------------------------------

  Stream<List<Ticket>> _tickets(Query<Map<String, dynamic>> q) => q
      .snapshots()
      .map((s) => s.docs.map(Ticket.fromDoc).toList()..sort(Ticket.compare));

  Stream<List<Ticket>> watchTickets(String pgId) =>
      _tickets(_db.collection(FirestorePaths.tickets(pgId)));

  Stream<List<Ticket>> watchTicketsRaisedBy(String pgId, String uid) => _tickets(
        _db
            .collection(FirestorePaths.tickets(pgId))
            .where('raisedBy', isEqualTo: uid),
      );

  Stream<List<Ticket>> watchTicketsAssignedTo(String pgId, String uid) =>
      _tickets(
        _db
            .collection(FirestorePaths.tickets(pgId))
            .where('assignedTo', isEqualTo: uid),
      );

  Future<void> raiseTicket(
    String pgId, {
    required String uid,
    required String name,
    required String title,
    required String description,
    required String category,
    String? roomNumber,
  }) =>
      _db.collection(FirestorePaths.tickets(pgId)).add({
        'title': title.trim(),
        'description': description.trim(),
        'category': category,
        'status': TicketStatus.pending.name,
        'raisedBy': uid,
        'raisedByName': name,
        'roomNumber': roomNumber,
        'assignedTo': null,
        'assignedToName': null,
        'createdAt': FieldValue.serverTimestamp(),
        'resolvedAt': null,
      });

  Future<void> setTicketStatus(String pgId, String id, TicketStatus status) =>
      _db.doc(FirestorePaths.ticket(pgId, id)).update({
        'status': status.name,
        'resolvedAt': status == TicketStatus.resolved
            ? FieldValue.serverTimestamp()
            : null,
      });

  /// Pass null to unassign.
  Future<void> assignTicket(
    String pgId,
    String id, {
    String? staffUid,
    String? staffName,
  }) =>
      _db.doc(FirestorePaths.ticket(pgId, id)).update({
        'assignedTo': staffUid,
        'assignedToName': staffName,
      });

  Future<void> deleteTicket(String pgId, String id) =>
      _db.doc(FirestorePaths.ticket(pgId, id)).delete();

  // ---- meals ----------------------------------------------------------

  Stream<List<MealEntry>> watchMealDay(String pgId, String day) => _db
      .collection(FirestorePaths.mealAttendanceDay(pgId, day))
      .snapshots()
      .map((s) => s.docs.map(MealEntry.fromDoc).toList()
        ..sort((a, b) => a.name.compareTo(b.name)));

  Stream<MealEntry?> watchMyMeal(String pgId, String day, String uid) => _db
      .doc(FirestorePaths.mealEntry(pgId, day, uid))
      .snapshots()
      .map((d) => d.exists ? MealEntry.fromDoc(d) : null);

  Future<void> saveMyMeal(String pgId, String day, MealEntry entry) => _db
      .doc(FirestorePaths.mealEntry(pgId, day, entry.uid))
      .set(entry.toMap(), SetOptions(merge: true));

  // ---- amenities ------------------------------------------------------

  Stream<List<Amenity>> watchAmenities(String pgId) => _db
      .collection(FirestorePaths.amenities(pgId))
      .snapshots()
      .map((s) => s.docs.map(Amenity.fromDoc).toList()
        ..sort((a, b) => a.name.compareTo(b.name)));

  Future<void> addAmenity(String pgId, {required String name, required String kind}) =>
      _db.collection(FirestorePaths.amenities(pgId)).add({
        'name': name.trim(),
        'kind': kind,
        'inUse': false,
        'usedBy': null,
        'usedByName': null,
        'since': null,
      });

  Future<void> deleteAmenity(String pgId, String id) =>
      _db.doc(FirestorePaths.amenity(pgId, id)).delete();

  /// Marks an amenity as in use by [uid], or frees it when [uid] is null.
  /// Runs in a transaction so two people can't grab the machine at once.
  Future<void> setAmenityUse(
    String pgId,
    String id, {
    required String? uid,
    String? name,
  }) =>
      _db.runTransaction((tx) async {
        final ref = _db.doc(FirestorePaths.amenity(pgId, id));
        final snap = await tx.get(ref);
        final current = Amenity.fromDoc(snap);
        if (uid != null && current.inUse && current.usedBy != uid) {
          throw StateError(
            '${current.name} was just taken by ${current.usedByName ?? 'someone'}.',
          );
        }
        tx.update(ref, {
          'inUse': uid != null,
          'usedBy': uid,
          'usedByName': name,
          'since': uid == null ? null : FieldValue.serverTimestamp(),
        });
      });

  // ---- notices --------------------------------------------------------

  Stream<List<Notice>> watchNotices(String pgId) => _db
      .collection(FirestorePaths.notices(pgId))
      .snapshots()
      .map((s) => s.docs.map(Notice.fromDoc).toList()..sort(Notice.compare));

  Future<void> postNotice(
    String pgId, {
    required String title,
    required String body,
    required bool pinned,
  }) =>
      _db.collection(FirestorePaths.notices(pgId)).add({
        'title': title.trim(),
        'body': body.trim(),
        'pinned': pinned,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> setNoticePinned(String pgId, String id, bool pinned) =>
      _db.doc(FirestorePaths.notice(pgId, id)).update({'pinned': pinned});

  Future<void> deleteNotice(String pgId, String id) =>
      _db.doc(FirestorePaths.notice(pgId, id)).delete();

  // ---- entry & exit ---------------------------------------------------

  /// The latest entries across the PG (admin view).
  Stream<List<EntryExitLog>> watchLogs(String pgId, {int limit = 150}) => _db
      .collection(FirestorePaths.entryExitLogs(pgId))
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(EntryExitLog.fromDoc).toList());

  /// One resident's own entries. The `uid` filter is required by the rules.
  Stream<List<EntryExitLog>> watchMyLogs(String pgId, String uid) => _db
      .collection(FirestorePaths.entryExitLogs(pgId))
      .where('uid', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(EntryExitLog.fromDoc).toList()
        ..sort((a, b) => b.at.compareTo(a.at)));

  Future<void> logMovement(
    String pgId, {
    required String uid,
    required String name,
    required Direction direction,
    String? roomNumber,
    String? note,
  }) =>
      _db.collection(FirestorePaths.entryExitLogs(pgId)).add({
        'uid': uid,
        'name': name,
        'direction': direction.name,
        'roomNumber': roomNumber,
        'note': (note ?? '').trim().isEmpty ? null : note!.trim(),
        'at': FieldValue.serverTimestamp(),
      });
}

final operationsRepositoryProvider =
    Provider((ref) => OperationsRepository(ref.watch(firestoreProvider)));

final ticketsProvider = StreamProvider.autoDispose.family<List<Ticket>, String>(
  (ref, pgId) => ref.watch(operationsRepositoryProvider).watchTickets(pgId),
);

final myTicketsProvider =
    StreamProvider.autoDispose.family<List<Ticket>, PgKey>(
  (ref, k) =>
      ref.watch(operationsRepositoryProvider).watchTicketsRaisedBy(k.pgId, k.uid),
);

final assignedTicketsProvider =
    StreamProvider.autoDispose.family<List<Ticket>, PgKey>(
  (ref, k) => ref
      .watch(operationsRepositoryProvider)
      .watchTicketsAssignedTo(k.pgId, k.uid),
);

final mealDayProvider =
    StreamProvider.autoDispose.family<List<MealEntry>, PgDay>(
  (ref, k) => ref.watch(operationsRepositoryProvider).watchMealDay(k.pgId, k.day),
);

final myMealProvider = StreamProvider.autoDispose
    .family<MealEntry?, ({String pgId, String day, String uid})>(
  (ref, k) =>
      ref.watch(operationsRepositoryProvider).watchMyMeal(k.pgId, k.day, k.uid),
);

final amenitiesProvider =
    StreamProvider.autoDispose.family<List<Amenity>, String>(
  (ref, pgId) => ref.watch(operationsRepositoryProvider).watchAmenities(pgId),
);

final noticesProvider = StreamProvider.autoDispose.family<List<Notice>, String>(
  (ref, pgId) => ref.watch(operationsRepositoryProvider).watchNotices(pgId),
);

final logsProvider =
    StreamProvider.autoDispose.family<List<EntryExitLog>, String>(
  (ref, pgId) => ref.watch(operationsRepositoryProvider).watchLogs(pgId),
);

final myLogsProvider =
    StreamProvider.autoDispose.family<List<EntryExitLog>, PgKey>(
  (ref, k) => ref.watch(operationsRepositoryProvider).watchMyLogs(k.pgId, k.uid),
);
