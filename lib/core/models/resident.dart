import 'package:cloud_firestore/cloud_firestore.dart';

import 'read_helpers.dart';

enum ResidentStatus { pending, active, left }

/// Lives at /pgs/{pgId}/residents/{uid} — a resident's membership in *this*
/// PG: their room/bed, locked-in rent, and status. This is distinct from
/// /users/{uid}, the resident's global profile, which this document links
/// back to by sharing the same uid as its document id.
///
/// The document is first created by the resident as a join request
/// (status `pending`, only name/phone/preference fields). Room, bed and
/// rent are filled in by the `approveResident` Cloud Function — see
/// firestore.rules: a resident can never write their own rent.
class Resident {
  const Resident({
    required this.uid,
    required this.pgId,
    required this.name,
    required this.phone,
    required this.status,
    required this.sharingType,
    this.roomId,
    this.roomNumber,
    this.bedId,
    this.baseRent = 0,
    this.addonIds = const [],
    this.totalRent = 0,
    this.note,
    required this.requestedAt,
    this.joinedAt,
  });

  final String uid;
  final String pgId;
  final String name;
  final String phone;
  final ResidentStatus status;

  /// The sharing type they asked for when requesting to join.
  final String sharingType;
  final String? roomId;
  final String? roomNumber;
  final String? bedId;
  final double baseRent;
  final List<String> addonIds;
  final double totalRent; // baseRent + sum(addon prices), locked at join time
  final String? note;
  final DateTime requestedAt;
  final DateTime? joinedAt;

  factory Resident.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String pgId,
  ) {
    final data = doc.data() ?? const {};
    return Resident(
      uid: doc.id,
      pgId: pgId,
      name: readString(data['name'], 'Resident'),
      phone: readString(data['phone']),
      status: readEnum(
        ResidentStatus.values,
        data['status'],
        ResidentStatus.pending,
      ),
      sharingType: readString(data['sharingType'], 'double'),
      roomId: readOptString(data['roomId']),
      roomNumber: readOptString(data['roomNumber']),
      bedId: readOptString(data['bedId']),
      baseRent: readDouble(data['baseRent']),
      addonIds: readStrings(data['addonIds']),
      totalRent: readDouble(data['totalRent']),
      note: readOptString(data['note']),
      requestedAt: readTime(data['requestedAt']) ?? DateTime.now(),
      joinedAt: readTime(data['joinedAt']),
    );
  }

  /// "Room 204 · Bed B", or null before a bed is assigned.
  String? get placeLabel {
    final room = roomNumber;
    if (room == null) return null;
    final bed = bedId;
    return bed == null ? 'Room $room' : 'Room $room, bed $bed';
  }
}
