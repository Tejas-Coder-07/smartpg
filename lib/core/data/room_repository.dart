import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/firestore_paths.dart';
import '../models/room.dart';
import '../utils/format.dart';
import 'pg_repository.dart';

const _bedLetters = ['A', 'B', 'C', 'D', 'E', 'F'];

class RoomRepository {
  RoomRepository(this._db);

  final FirebaseFirestore _db;

  Stream<List<Room>> watchRooms(String pgId) => _db
      .collection(FirestorePaths.rooms(pgId))
      .snapshots()
      .map((snap) => snap.docs.map(Room.fromDoc).toList()..sort(Room.compare));

  Future<void> addRoom(
    String pgId, {
    required String roomNumber,
    required String sharingType,
    required double baseRent,
    required int floor,
  }) async {
    final number = roomNumber.trim();
    final clash = await _db
        .collection(FirestorePaths.rooms(pgId))
        .where('roomNumber', isEqualTo: number)
        .limit(1)
        .get();
    if (clash.docs.isNotEmpty) {
      throw StateError('Room $number already exists.');
    }
    final room = Room(
      id: '',
      roomNumber: number,
      sharingType: sharingType,
      baseRent: baseRent,
      floor: floor,
      beds: [
        for (var i = 0; i < bedsFor(sharingType); i++)
          Bed(bedId: _bedLetters[i]),
      ],
    );
    await _db.collection(FirestorePaths.rooms(pgId)).add(room.toMap());
  }

  /// Changes number, rent or sharing type. Beds are added or removed to
  /// match the sharing type; an occupied bed is never removed.
  Future<void> updateRoom(
    String pgId,
    Room room, {
    required String roomNumber,
    required String sharingType,
    required double baseRent,
    required int floor,
  }) async {
    final target = bedsFor(sharingType);
    final beds = [...room.beds];
    while (beds.length < target) {
      final used = beds.map((b) => b.bedId).toSet();
      beds.add(Bed(bedId: _bedLetters.firstWhere((l) => !used.contains(l))));
    }
    while (beds.length > target) {
      final vacantIndex = beds.lastIndexWhere((b) => b.isVacant);
      if (vacantIndex < 0) {
        throw StateError(
          'Room ${room.roomNumber} has residents in every bed. Move someone '
          'out before making it smaller.',
        );
      }
      beds.removeAt(vacantIndex);
    }
    await _db.doc(FirestorePaths.room(pgId, room.id)).update({
      'roomNumber': roomNumber.trim(),
      'sharingType': sharingType,
      'baseRent': baseRent,
      'floor': floor,
      'beds': beds.map((b) => b.toMap()).toList(),
    });
  }

  /// Sets the base rent on every room of a sharing type. Residents already
  /// living there keep the rent locked in when they joined.
  Future<void> applyRent(String pgId, String sharingType, double rent) async {
    final rooms = await _db
        .collection(FirestorePaths.rooms(pgId))
        .where('sharingType', isEqualTo: sharingType)
        .get();
    final batch = _db.batch();
    for (final r in rooms.docs) {
      batch.update(r.reference, {'baseRent': rent});
    }
    await batch.commit();
  }

  Future<void> deleteRoom(String pgId, Room room) async {
    if (!room.isEmpty) {
      throw StateError(
        'Room ${room.roomNumber} still has residents. Move them out first.',
      );
    }
    return _db.doc(FirestorePaths.room(pgId, room.id)).delete();
  }
}

final roomRepositoryProvider =
    Provider((ref) => RoomRepository(ref.watch(firestoreProvider)));

final roomsProvider = StreamProvider.autoDispose.family<List<Room>, String>(
  (ref, pgId) => ref.watch(roomRepositoryProvider).watchRooms(pgId),
);

/// A single room, for a resident looking at where they live.
final roomProvider =
    StreamProvider.autoDispose.family<Room?, ({String pgId, String roomId})>(
  (ref, key) => ref
      .watch(firestoreProvider)
      .doc(FirestorePaths.room(key.pgId, key.roomId))
      .snapshots()
      .map((d) => d.exists ? Room.fromDoc(d) : null),
);
