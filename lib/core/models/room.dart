import 'package:cloud_firestore/cloud_firestore.dart';

import 'read_helpers.dart';

class Bed {
  const Bed({required this.bedId, this.residentUid, this.residentName});

  final String bedId;
  // null when the bed is vacant — this is what the live vacancy dashboard
  // (PRD Section 5, Facility & Support) queries against.
  final String? residentUid;
  final String? residentName;

  bool get isVacant => residentUid == null;

  factory Bed.fromMap(Map<String, dynamic> map) => Bed(
        bedId: readString(map['bedId']),
        residentUid: readOptString(map['residentUid']),
        residentName: readOptString(map['residentName']),
      );

  Map<String, dynamic> toMap() => {
        'bedId': bedId,
        'residentUid': residentUid,
        'residentName': residentName,
      };
}

/// Lives at /pgs/{pgId}/rooms/{roomId}. Beds are embedded rather than a
/// further subcollection — a room realistically has 1-4 beds, well under
/// Firestore's document size limits, and embedding means flipping one bed's
/// occupancy is a single-document write instead of a batched one.
class Room {
  const Room({
    required this.id,
    required this.roomNumber,
    required this.sharingType,
    required this.baseRent,
    required this.beds,
    this.floor = 0,
  });

  final String id;
  final String roomNumber;
  final String sharingType; // "single", "double", "triple", "quad"
  final double baseRent; // per bed, per month
  final List<Bed> beds;
  final int floor;

  int get vacantBedCount => beds.where((b) => b.isVacant).length;
  int get occupiedBedCount => beds.length - vacantBedCount;
  bool get isEmpty => vacantBedCount == beds.length;

  Bed? get firstVacantBed {
    for (final b in beds) {
      if (b.isVacant) return b;
    }
    return null;
  }

  factory Room.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return Room(
      id: doc.id,
      roomNumber: readString(data['roomNumber'], '?'),
      sharingType: readString(data['sharingType'], 'single'),
      baseRent: readDouble(data['baseRent']),
      floor: readInt(data['floor']),
      beds: (data['beds'] is List ? data['beds'] as List : const [])
          .whereType<Map>()
          .map((b) => Bed.fromMap(Map<String, dynamic>.from(b)))
          .toList(),
    );
  }

  Map<String, dynamic> toMap() => {
        'roomNumber': roomNumber,
        'sharingType': sharingType,
        'baseRent': baseRent,
        'floor': floor,
        'beds': beds.map((b) => b.toMap()).toList(),
      };

  /// Natural sort: "2" before "10", "G1" before "G2".
  static int compare(Room a, Room b) {
    final byFloor = a.floor.compareTo(b.floor);
    if (byFloor != 0) return byFloor;
    final na = int.tryParse(a.roomNumber);
    final nb = int.tryParse(b.roomNumber);
    if (na != null && nb != null) return na.compareTo(nb);
    return a.roomNumber.compareTo(b.roomNumber);
  }
}
