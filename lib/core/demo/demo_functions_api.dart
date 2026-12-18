import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/firestore_paths.dart';
import '../data/functions_api.dart';
import '../models/app_role.dart';
import 'demo_backend.dart';

/// The Cloud Functions in functions/src/index.ts, run inside the app
/// against the demo database. Same checks, same writes, same error
/// messages — so screens behave exactly as they will in live mode.
class DemoFunctionsApi extends FunctionsApi {
  DemoFunctionsApi() : super(null);

  DemoBackend get _backend => DemoBackend.instance;
  FirebaseFirestore get _db => DemoBackend.instance.db;

  /// A short pause so buttons show their progress state, like a real call.
  Future<void> _network() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  static final _mobile = RegExp(r'^\+91[6-9]\d{9}$');

  String _phone(String phone) {
    final clean = phone.replaceAll(RegExp(r'\s'), '');
    if (!_mobile.hasMatch(clean)) {
      throw StateError('Enter a 10-digit Indian mobile number.');
    }
    return clean;
  }

  String _required(String value, String label) {
    if (value.trim().isEmpty) throw StateError('$label is required.');
    return value.trim();
  }

  @override
  Future<String> provisionPg({
    required String name,
    required String address,
    required String adminPhone,
  }) async {
    await _network();
    final pgName = _required(name, 'PG name');
    final pgAddress = _required(address, 'Address');
    final adminUid = _backend.uidForPhone(_phone(adminPhone));
    final role = _backend.claimsFor(adminUid).role;
    if (role == AppRole.resident || role == AppRole.staff) {
      throw StateError(
        'That number is already a ${role.label.toLowerCase()} at a PG. '
        'Use a different number for the admin.',
      );
    }
    final ref = _db.collection(FirestorePaths.pgs).doc();
    await ref.set({
      'name': pgName,
      'address': pgAddress,
      'adminUids': [adminUid],
      'subscriptionPlan': 'monthly',
      'subscriptionStatus': 'trial',
      'rentBySharing': <String, dynamic>{},
      'addons': <Object>[],
      'upiId': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.grantRole(adminUid, AppRole.pgAdmin, ref.id);
    return ref.id;
  }

  @override
  Future<void> addCoAdmin({required String pgId, required String phone}) async {
    await _network();
    final pgRef = _db.doc(FirestorePaths.pg(pgId));
    final pg = await pgRef.get();
    final adminUids =
        (pg.data()?['adminUids'] as List?)?.whereType<String>().toList() ??
            <String>[];
    if (adminUids.length >= 2) {
      throw StateError('A PG can have two admins at most.');
    }
    final uid = _backend.uidForPhone(_phone(phone));
    if (adminUids.contains(uid)) {
      throw StateError('That number is already an admin here.');
    }
    final role = _backend.claimsFor(uid).role;
    if (role == AppRole.resident || role == AppRole.staff) {
      throw StateError(
        'That number is a ${role.label.toLowerCase()} at a PG. Use a different number.',
      );
    }
    _backend.grantRole(uid, AppRole.pgAdmin, pgId);
    await pgRef.update({
      'adminUids': FieldValue.arrayUnion([uid]),
    });
  }

  @override
  Future<void> approveResident({
    required String pgId,
    required String residentUid,
    required String roomId,
    required String bedId,
    required List<String> addonIds,
  }) async {
    await _network();
    final pgRef = _db.doc(FirestorePaths.pg(pgId));
    final residentRef = _db.doc(FirestorePaths.resident(pgId, residentUid));
    final roomRef = _db.doc(FirestorePaths.room(pgId, roomId));

    final pg = (await pgRef.get()).data() ?? const <String, dynamic>{};
    final resident = await residentRef.get();
    final room = await roomRef.get();
    final residentData = resident.data();
    final roomData = room.data();

    if (residentData == null || residentData['status'] != 'pending') {
      throw StateError('This request is no longer pending.');
    }
    if (roomData == null) throw StateError('That room no longer exists.');

    final beds = [
      for (final b in (roomData['beds'] as List? ?? const []))
        if (b is Map) Map<String, dynamic>.from(b),
    ];
    final bed = beds.where((b) => b['bedId'] == bedId).firstOrNull;
    if (bed == null) throw StateError('That bed doesn\'t exist.');
    if (bed['residentUid'] != null) {
      throw StateError('That bed was just taken. Pick another.');
    }

    var addonTotal = 0.0;
    for (final a in (pg['addons'] as List? ?? const [])) {
      if (a is Map && addonIds.contains(a['id'])) {
        addonTotal += (a['price'] as num?)?.toDouble() ?? 0;
      }
    }
    final baseRent = (roomData['baseRent'] as num?)?.toDouble() ?? 0;
    final name = residentData['name'] as String? ?? 'Resident';

    await roomRef.update({
      'beds': [
        for (final b in beds)
          b['bedId'] == bedId
              ? {...b, 'residentUid': residentUid, 'residentName': name}
              : b,
      ],
    });
    await residentRef.update({
      'status': 'active',
      'roomId': roomId,
      'roomNumber': roomData['roomNumber'],
      'bedId': bedId,
      'baseRent': baseRent,
      'addonIds': addonIds,
      'totalRent': baseRent + addonTotal,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await _db.doc(FirestorePaths.user(residentUid)).set(
      {'pendingJoin': FieldValue.delete()},
      SetOptions(merge: true),
    );
    _backend.grantRole(residentUid, AppRole.resident, pgId);
  }

  @override
  Future<void> rejectResident({
    required String pgId,
    required String residentUid,
  }) async {
    await _network();
    final ref = _db.doc(FirestorePaths.resident(pgId, residentUid));
    final snap = await ref.get();
    if (snap.data()?['status'] != 'pending') {
      throw StateError('This request is no longer pending.');
    }
    await ref.delete();
    await _db.doc(FirestorePaths.user(residentUid)).set(
      {'pendingJoin': FieldValue.delete()},
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> moveOutResident({
    required String pgId,
    required String residentUid,
  }) async {
    await _network();
    final residentRef = _db.doc(FirestorePaths.resident(pgId, residentUid));
    final resident = (await residentRef.get()).data();
    if (resident == null || resident['status'] != 'active') {
      throw StateError('This resident isn\'t currently staying here.');
    }
    final roomId = resident['roomId'] as String?;
    if (roomId != null) {
      final roomRef = _db.doc(FirestorePaths.room(pgId, roomId));
      final room = (await roomRef.get()).data();
      if (room != null) {
        await roomRef.update({
          'beds': [
            for (final b in (room['beds'] as List? ?? const []))
              if (b is Map)
                b['residentUid'] == residentUid
                    ? {
                        ...Map<String, dynamic>.from(b),
                        'residentUid': null,
                        'residentName': null,
                      }
                    : Map<String, dynamic>.from(b),
          ],
        });
      }
    }
    await residentRef.update({
      'status': 'left',
      'roomId': null,
      'roomNumber': null,
      'bedId': null,
      'leftAt': FieldValue.serverTimestamp(),
    });
    _backend.revokePg(residentUid, pgId);
  }

  @override
  Future<void> addStaffMember({
    required String pgId,
    required String phone,
    required String name,
    required String title,
  }) async {
    await _network();
    final staffName = _required(name, 'Name');
    final staffTitle = _required(title, 'Role');
    final clean = _phone(phone);
    final uid = _backend.uidForPhone(clean);
    final role = _backend.claimsFor(uid).role;
    if (role == AppRole.pgAdmin || role == AppRole.resident) {
      throw StateError(
        'That number is already a '
        '${role == AppRole.pgAdmin ? 'PG admin' : 'resident'}. '
        'Use a different number.',
      );
    }
    _backend.grantRole(uid, AppRole.staff, pgId);
    await _db.doc(FirestorePaths.staffMember(pgId, uid)).set({
      'name': staffName,
      'phone': clean,
      'title': staffTitle,
      'clockedIn': false,
      'lastClockAt': null,
      'addedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> removeStaffMember({
    required String pgId,
    required String staffUid,
  }) async {
    await _network();
    final open = await _db
        .collection(FirestorePaths.tickets(pgId))
        .where('assignedTo', isEqualTo: staffUid)
        .get();
    for (final t in open.docs) {
      if (t.data()['status'] != 'resolved') {
        await t.reference.update({'assignedTo': null, 'assignedToName': null});
      }
    }
    await _db.doc(FirestorePaths.staffMember(pgId, staffUid)).delete();
    _backend.revokePg(staffUid, pgId);
  }
}
