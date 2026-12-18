import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'read_helpers.dart';

/// /pgs/{pgId}/staff/{uid} — added by a PG Admin through the
/// `addStaffMember` Cloud Function. The staff member can only flip their
/// own clock fields.
class StaffMember {
  const StaffMember({
    required this.uid,
    required this.name,
    required this.phone,
    required this.title,
    required this.clockedIn,
    this.lastClockAt,
  });

  final String uid;
  final String name;
  final String phone;

  /// What they do: "Cook", "Housekeeping", "Security"…
  final String title;
  final bool clockedIn;
  final DateTime? lastClockAt;

  factory StaffMember.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return StaffMember(
      uid: doc.id,
      name: readString(data['name'], 'Staff'),
      phone: readString(data['phone']),
      title: readString(data['title'], 'Staff'),
      clockedIn: readBool(data['clockedIn']),
      lastClockAt: readTime(data['lastClockAt']),
    );
  }
}

/// /pgs/{pgId}/mealAttendance/{yyyy-MM-dd}/entries/{uid} — one resident's
/// plan for one day. Missing document means "eating everything", which is
/// the common case, so residents only touch it to opt out.
class MealEntry {
  const MealEntry({
    required this.uid,
    required this.name,
    this.breakfast = true,
    this.lunch = true,
    this.dinner = true,
    this.lunchBox = false,
    this.lunchBoxNote,
    this.roomNumber,
  });

  final String uid;
  final String name;
  final bool breakfast;
  final bool lunch;
  final bool dinner;

  /// Packed lunch instead of eating in.
  final bool lunchBox;
  final String? lunchBoxNote;
  final String? roomNumber;

  factory MealEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return MealEntry(
      uid: doc.id,
      name: readString(data['name'], 'Resident'),
      breakfast: readBool(data['breakfast'], true),
      lunch: readBool(data['lunch'], true),
      dinner: readBool(data['dinner'], true),
      lunchBox: readBool(data['lunchBox']),
      lunchBoxNote: readOptString(data['lunchBoxNote']),
      roomNumber: readOptString(data['roomNumber']),
    );
  }

  MealEntry copyWith({
    bool? breakfast,
    bool? lunch,
    bool? dinner,
    bool? lunchBox,
    String? lunchBoxNote,
  }) =>
      MealEntry(
        uid: uid,
        name: name,
        roomNumber: roomNumber,
        breakfast: breakfast ?? this.breakfast,
        lunch: lunch ?? this.lunch,
        dinner: dinner ?? this.dinner,
        lunchBox: lunchBox ?? this.lunchBox,
        lunchBoxNote: lunchBoxNote ?? this.lunchBoxNote,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'roomNumber': roomNumber,
        'breakfast': breakfast,
        'lunch': lunch,
        'dinner': dinner,
        'lunchBox': lunchBox,
        'lunchBoxNote': lunchBoxNote,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

const amenityKinds = {
  'washer': ('Washing machine', Icons.local_laundry_service_outlined),
  'dryer': ('Dryer', Icons.dry_cleaning_outlined),
  'iron': ('Iron', Icons.iron_outlined),
  'geyser': ('Geyser', Icons.hot_tub_outlined),
  'tv': ('TV room', Icons.tv_rounded),
  'gym': ('Gym', Icons.fitness_center_rounded),
  'other': ('Other', Icons.widgets_outlined),
};

/// /pgs/{pgId}/amenities/{id} — shared things residents check before
/// walking over: "is the washing machine free?"
class Amenity {
  const Amenity({
    required this.id,
    required this.name,
    required this.kind,
    required this.inUse,
    this.usedBy,
    this.usedByName,
    this.since,
  });

  final String id;
  final String name;
  final String kind;
  final bool inUse;
  final String? usedBy;
  final String? usedByName;
  final DateTime? since;

  IconData get icon => amenityKinds[kind]?.$2 ?? Icons.widgets_outlined;

  factory Amenity.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return Amenity(
      id: doc.id,
      name: readString(data['name'], 'Amenity'),
      kind: readString(data['kind'], 'other'),
      inUse: readBool(data['inUse']),
      usedBy: readOptString(data['usedBy']),
      usedByName: readOptString(data['usedByName']),
      since: readTime(data['since']),
    );
  }
}

/// /pgs/{pgId}/notices/{id} — the notice board.
class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.body,
    required this.pinned,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final bool pinned;
  final DateTime createdAt;

  factory Notice.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return Notice(
      id: doc.id,
      title: readString(data['title'], 'Notice'),
      body: readString(data['body']),
      pinned: readBool(data['pinned']),
      createdAt: readTime(data['createdAt']) ?? DateTime.now(),
    );
  }

  /// Pinned first, then newest.
  static int compare(Notice a, Notice b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    return b.createdAt.compareTo(a.createdAt);
  }
}

enum Direction { out, back }

/// /pgs/{pgId}/entryExitLogs/{id} — append-only.
class EntryExitLog {
  const EntryExitLog({
    required this.id,
    required this.uid,
    required this.name,
    required this.direction,
    required this.at,
    this.note,
    this.roomNumber,
  });

  final String id;
  final String uid;
  final String name;
  final Direction direction;
  final DateTime at;
  final String? note;
  final String? roomNumber;

  factory EntryExitLog.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return EntryExitLog(
      id: doc.id,
      uid: readString(data['uid']),
      name: readString(data['name'], 'Resident'),
      direction: readEnum(Direction.values, data['direction'], Direction.out),
      at: readTime(data['at']) ?? DateTime.now(),
      note: readOptString(data['note']),
      roomNumber: readOptString(data['roomNumber']),
    );
  }
}
