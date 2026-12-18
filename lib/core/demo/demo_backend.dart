import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

import '../constants/firestore_paths.dart';
import '../models/app_role.dart';
import '../services/role_service.dart';
import '../utils/format.dart';

/// Who you can sign in as in demo mode.
enum DemoPersona { tenant, owner, staff, superAdmin, newUser }

extension DemoPersonaInfo on DemoPersona {
  String get label => switch (this) {
        DemoPersona.tenant => 'Tenant',
        DemoPersona.owner => 'PG owner',
        DemoPersona.staff => 'Staff',
        DemoPersona.superAdmin => 'Super admin',
        DemoPersona.newUser => 'New user',
      };

  /// One line under the chips saying what this person will see.
  String get blurb => switch (this) {
        DemoPersona.tenant =>
          'Arjun, room 102 at Sunrise Residency: rent, meals, tickets, amenities and notices.',
        DemoPersona.owner =>
          'Runs Sunrise Residency: rooms, rent ledger, profit, join requests, residents and staff.',
        DemoPersona.staff =>
          'Ramesh, housekeeping: clock in and work through the tasks assigned to him.',
        DemoPersona.superAdmin =>
          'Runs the SmartPG platform: every PG, subscriptions and metrics.',
        DemoPersona.newUser =>
          'Your own number: find a PG and ask for a bed. Staff an owner adds by number sign in here too.',
      };
}

/// The whole backend, in memory, for demo mode: a fake Firestore filled
/// with a sample PG, plus the role "claims" Cloud Functions would normally
/// set on each account. Everything resets when the app restarts.
class DemoBackend {
  DemoBackend._();

  static final DemoBackend instance = DemoBackend._();

  /// Stands in for FirebaseFirestore.instance — same API, no server.
  final FakeFirebaseFirestore db = FakeFirebaseFirestore();

  static const pgId = 'demo-pg';
  static const pgName = 'Sunrise Residency';
  static const ownerUid = 'demo-owner';
  static const tenantUid = 'demo-tenant';
  static const staffUid = 'demo-staff';
  static const superAdminUid = 'demo-super';

  final Map<String, RoleClaims> _claims = {};
  final Map<String, String> _uidByPhone = {};
  final Map<String, StreamSubscription<Object?>> _roomWatchers = {};
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    await _seed();
    _watchDirectory();
  }

  // ---- accounts & roles ----------------------------------------------

  RoleClaims claimsFor(String uid) => _claims[uid] ?? RoleClaims.none;

  /// The account behind a phone number, made up the first time it's seen.
  String uidForPhone(String phone) => _uidByPhone.putIfAbsent(
        phone,
        () => 'user-${phone.replaceAll(RegExp(r'\D'), '')}',
      );

  ({String uid, RoleClaims claims}) signIn(String phone, DemoPersona persona) {
    final uid = switch (persona) {
      DemoPersona.tenant => tenantUid,
      DemoPersona.owner => ownerUid,
      DemoPersona.staff => staffUid,
      DemoPersona.superAdmin => superAdminUid,
      DemoPersona.newUser => uidForPhone(phone),
    };
    return (uid: uid, claims: claimsFor(uid));
  }

  /// Same rules as grantRole() in functions/src/index.ts.
  void grantRole(String uid, AppRole role, String pgId) {
    final current = claimsFor(uid);
    if (current.role == AppRole.superAdmin && role != AppRole.superAdmin) {
      throw StateError(
        'That number belongs to a SmartPG Super Admin and can\'t be given a PG role.',
      );
    }
    final existing = current.role == role ? current.pgIds : const <String>[];
    _claims[uid] = RoleClaims(
      role: role,
      pgIds: List.unmodifiable({...existing, pgId}.toList()),
    );
  }

  /// Removes one PG from an account; drops the role when none are left.
  void revokePg(String uid, String pgId) {
    final current = claimsFor(uid);
    final remaining = current.pgIds.where((id) => id != pgId).toList();
    _claims[uid] = remaining.isEmpty
        ? RoleClaims.none
        : RoleClaims(role: current.role, pgIds: List.unmodifiable(remaining));
  }

  // ---- public directory (what syncPgDirectory / syncRoomVacancy do) ---

  void _watchDirectory() {
    db.collection(FirestorePaths.pgs).snapshots().listen((snap) {
      final ids = snap.docs.map((d) => d.id).toSet();
      for (final id in ids) {
        _roomWatchers.putIfAbsent(
          id,
          () => db
              .collection(FirestorePaths.rooms(id))
              .snapshots()
              .listen((_) => _syncListing(id)),
        );
        _syncListing(id);
      }
      final gone = _roomWatchers.keys.where((k) => !ids.contains(k)).toList();
      for (final id in gone) {
        _roomWatchers.remove(id)?.cancel();
        db.doc('${FirestorePaths.pgDirectory}/$id').delete();
      }
    });
  }

  Future<void> _syncListing(String id) async {
    final listing = db.doc('${FirestorePaths.pgDirectory}/$id');
    final pg = await db.doc(FirestorePaths.pg(id)).get();
    final data = pg.data();
    if (data == null || data['subscriptionStatus'] == 'cancelled') {
      await listing.delete();
      return;
    }
    final rooms = await db.collection(FirestorePaths.rooms(id)).get();
    var total = 0;
    var vacant = 0;
    for (final room in rooms.docs) {
      final beds = room.data()['beds'];
      if (beds is! List) continue;
      for (final bed in beds) {
        total++;
        if (bed is Map && bed['residentUid'] == null) vacant++;
      }
    }
    final addons = data['addons'] is List ? data['addons'] as List : const [];
    await listing.set({
      'name': data['name'] ?? '',
      'address': data['address'] ?? '',
      'rentBySharing': data['rentBySharing'] ?? const <String, dynamic>{},
      'addonNames': [
        for (final a in addons)
          if (a is Map && a['name'] is String) a['name'] as String,
      ],
      'totalBeds': total,
      'vacantBeds': vacant,
    });
  }

  // ---- sample data ----------------------------------------------------

  Future<void> _seed() async {
    final now = DateTime.now();
    Timestamp ago(Duration d) => Timestamp.fromDate(now.subtract(d));
    Timestamp at(DateTime t) => Timestamp.fromDate(t);

    // Accounts and their roles.
    const personaPhones = {
      '+919000000001': ownerUid,
      '+919000000002': tenantUid,
      '+919000000003': staffUid,
      '+919000000004': superAdminUid,
    };
    _uidByPhone.addAll(personaPhones);
    _claims[ownerUid] =
        const RoleClaims(role: AppRole.pgAdmin, pgIds: [pgId]);
    _claims[tenantUid] =
        const RoleClaims(role: AppRole.resident, pgIds: [pgId]);
    _claims[staffUid] = const RoleClaims(role: AppRole.staff, pgIds: [pgId]);
    _claims[superAdminUid] =
        const RoleClaims(role: AppRole.superAdmin, pgIds: []);

    // ---- PGs ----
    await db.doc(FirestorePaths.pg(pgId)).set({
      'name': pgName,
      'address': '14th Cross, Sector 4, HSR Layout, Bengaluru',
      'adminUids': [ownerUid],
      'subscriptionPlan': 'monthly',
      'subscriptionStatus': 'active',
      'rentBySharing': {'single': 12000, 'double': 8500, 'triple': 6500},
      'addons': [
        {'id': 'meals', 'name': 'Meals (3 a day)', 'price': 3000},
        {'id': 'laundry', 'name': 'Laundry', 'price': 600},
        {'id': 'wifi', 'name': 'High-speed Wi-Fi', 'price': 400},
      ],
      'upiId': 'sunrisepg@okhdfcbank',
      'createdAt': ago(const Duration(days: 210)),
      'renewsAt': at(now.add(const Duration(days: 18))),
    });
    await db.doc(FirestorePaths.pg('pg-greennest')).set({
      'name': 'Green Nest Co-living',
      'address': '5th Block, Koramangala, Bengaluru',
      'adminUids': ['owner-greennest'],
      'subscriptionPlan': 'yearly',
      'subscriptionStatus': 'active',
      'rentBySharing': {'double': 9500, 'triple': 7500},
      'addons': [
        {'id': 'meals', 'name': 'Meals', 'price': 3200},
      ],
      'upiId': null,
      'createdAt': ago(const Duration(days: 120)),
      'renewsAt': at(now.add(const Duration(days: 245))),
    });
    await db.doc(FirestorePaths.pg('pg-lakeview')).set({
      'name': 'Lakeview Stay',
      'address': 'Outer Ring Road, Bellandur, Bengaluru',
      'adminUids': ['owner-lakeview'],
      'subscriptionPlan': 'monthly',
      'subscriptionStatus': 'trial',
      'rentBySharing': {'single': 14000, 'double': 10000},
      'addons': [
        {'id': 'wifi', 'name': 'Wi-Fi', 'price': 500},
      ],
      'upiId': null,
      'createdAt': ago(const Duration(days: 9)),
      'renewsAt': at(now.add(const Duration(days: 5))),
    });

    // ---- rooms ----
    Map<String, Object?> bed(String id, [String? uid, String? name]) =>
        {'bedId': id, 'residentUid': uid, 'residentName': name};

    Future<void> room(
      String pg,
      String id, {
      required String number,
      required String sharing,
      required double rent,
      required int floor,
      required List<Map<String, Object?>> beds,
    }) =>
        db.doc(FirestorePaths.room(pg, id)).set({
          'roomNumber': number,
          'sharingType': sharing,
          'baseRent': rent,
          'floor': floor,
          'beds': beds,
        });

    await room(pgId, 'r101',
        number: '101', sharing: 'single', rent: 12000, floor: 1,
        beds: [bed('A', 'r-rahul', 'Rahul Verma')]);
    await room(pgId, 'r102',
        number: '102', sharing: 'double', rent: 8500, floor: 1,
        beds: [
          bed('A', tenantUid, 'Arjun Mehta'),
          bed('B', 'r-vikram', 'Vikram Rao'),
        ]);
    await room(pgId, 'r103',
        number: '103', sharing: 'double', rent: 8500, floor: 1,
        beds: [bed('A'), bed('B')]);
    await room(pgId, 'r201',
        number: '201', sharing: 'triple', rent: 6500, floor: 2,
        beds: [bed('A', 'r-karthik', 'Karthik Iyer'), bed('B'), bed('C')]);
    await room(pgId, 'r202',
        number: '202', sharing: 'single', rent: 12000, floor: 2,
        beds: [bed('A')]);

    await room('pg-greennest', 'g1',
        number: 'G1', sharing: 'double', rent: 9500, floor: 0,
        beds: [bed('A', 'gn-1', 'Resident'), bed('B', 'gn-2', 'Resident')]);
    await room('pg-greennest', 'g2',
        number: 'G2', sharing: 'triple', rent: 7500, floor: 0,
        beds: [bed('A', 'gn-3', 'Resident'), bed('B'), bed('C')]);
    await room('pg-lakeview', 'l1',
        number: '1', sharing: 'single', rent: 14000, floor: 1,
        beds: [bed('A')]);
    await room('pg-lakeview', 'l2',
        number: '2', sharing: 'double', rent: 10000, floor: 1,
        beds: [bed('A'), bed('B')]);

    // ---- residents of Sunrise ----
    Future<void> resident(
      String uid, {
      required String name,
      required String phone,
      required String status,
      required String sharing,
      String? roomId,
      String? roomNumber,
      String? bedId,
      double baseRent = 0,
      List<String> addonIds = const [],
      double totalRent = 0,
      String? note,
      required Duration requested,
      Duration? joined,
    }) async {
      await db.doc(FirestorePaths.resident(pgId, uid)).set({
        'name': name,
        'phone': phone,
        'status': status,
        'sharingType': sharing,
        'roomId': roomId,
        'roomNumber': roomNumber,
        'bedId': bedId,
        'baseRent': baseRent,
        'addonIds': addonIds,
        'totalRent': totalRent,
        'note': note,
        'requestedAt': ago(requested),
        'joinedAt': joined == null ? null : ago(joined),
      });
      await db.doc(FirestorePaths.user(uid)).set({
        'phoneNumber': phone,
        'name': name,
        if (status == 'pending')
          'pendingJoin': {
            'pgId': pgId,
            'pgName': pgName,
            'requestedAt': ago(requested),
          },
      });
      if (status == 'active') {
        _claims[uid] = const RoleClaims(role: AppRole.resident, pgIds: [pgId]);
      }
    }

    await resident(tenantUid,
        name: 'Arjun Mehta', phone: '+919000000002', status: 'active',
        sharing: 'double', roomId: 'r102', roomNumber: '102', bedId: 'A',
        baseRent: 8500, addonIds: ['meals', 'wifi'], totalRent: 11900,
        requested: const Duration(days: 160), joined: const Duration(days: 158));
    await resident('r-rahul',
        name: 'Rahul Verma', phone: '+919845012345', status: 'active',
        sharing: 'single', roomId: 'r101', roomNumber: '101', bedId: 'A',
        baseRent: 12000, addonIds: ['meals'], totalRent: 15000,
        requested: const Duration(days: 200), joined: const Duration(days: 198));
    await resident('r-vikram',
        name: 'Vikram Rao', phone: '+919880023456', status: 'active',
        sharing: 'double', roomId: 'r102', roomNumber: '102', bedId: 'B',
        baseRent: 8500, totalRent: 8500,
        requested: const Duration(days: 95), joined: const Duration(days: 93));
    await resident('r-karthik',
        name: 'Karthik Iyer', phone: '+919731034567', status: 'active',
        sharing: 'triple', roomId: 'r201', roomNumber: '201', bedId: 'A',
        baseRent: 6500, addonIds: ['laundry'], totalRent: 7100,
        requested: const Duration(days: 70), joined: const Duration(days: 68));
    await resident('r-rohit',
        name: 'Rohit Das', phone: '+919900045678', status: 'left',
        sharing: 'double', baseRent: 8500, totalRent: 8500,
        requested: const Duration(days: 190), joined: const Duration(days: 188));
    await resident('p-neha',
        name: 'Neha Sharma', phone: '+919986056789', status: 'pending',
        sharing: 'double',
        note: 'Joining Infosys next week. Would like a room near the stairs.',
        requested: const Duration(hours: 5));
    await resident('p-aman',
        name: 'Aman Gupta', phone: '+919620067890', status: 'pending',
        sharing: 'triple', note: 'Student, need a bed from the 1st.',
        requested: const Duration(days: 1, hours: 3));

    // Profiles for the people who aren't residents.
    await db.doc(FirestorePaths.user(ownerUid)).set(
        {'phoneNumber': '+919000000001', 'name': 'Priya Nair'});
    await db.doc(FirestorePaths.user(staffUid)).set(
        {'phoneNumber': '+919000000003', 'name': 'Ramesh Kumar'});
    await db.doc(FirestorePaths.user(superAdminUid)).set(
        {'phoneNumber': '+919000000004', 'name': 'SmartPG Admin'});

    // ---- staff ----
    await db.doc(FirestorePaths.staffMember(pgId, staffUid)).set({
      'name': 'Ramesh Kumar',
      'phone': '+919000000003',
      'title': 'Housekeeping',
      'clockedIn': false,
      'lastClockAt': ago(const Duration(hours: 14)),
      'addedAt': ago(const Duration(days: 150)),
    });
    await db.doc(FirestorePaths.staffMember(pgId, 's-lakshmi')).set({
      'name': 'Lakshmi Devi',
      'phone': '+919448078901',
      'title': 'Cook',
      'clockedIn': true,
      'lastClockAt': ago(const Duration(hours: 3)),
      'addedAt': ago(const Duration(days: 180)),
    });
    _claims['s-lakshmi'] = const RoleClaims(role: AppRole.staff, pgIds: [pgId]);

    // ---- ledger: six months of rent and expenses ----
    final ledger = db.collection(FirestorePaths.ledger(pgId));
    Future<void> entry({
      required String type,
      required double amount,
      required String category,
      required DateTime date,
      String? residentUid,
      String? residentName,
      String? forMonth,
      String? note,
    }) =>
        ledger.add({
          'type': type,
          'amount': amount,
          'category': category,
          'residentUid': residentUid,
          'residentName': residentName,
          'forMonth': forMonth,
          'note': note,
          'date': at(date),
          'createdBy': ownerUid,
          'createdAt': at(date),
        });

    const payers = [
      (tenantUid, 'Arjun Mehta', 11900.0),
      ('r-rahul', 'Rahul Verma', 15000.0),
      ('r-vikram', 'Vikram Rao', 8500.0),
      ('r-karthik', 'Karthik Iyer', 7100.0),
    ];
    const expenses = [
      ('groceries', 17500.0, 'Vegetables, rice, dal, milk'),
      ('utilities', 6900.0, 'Electricity and water'),
      ('salaries', 24000.0, 'Cook and housekeeping'),
      ('cleaning', 2800.0, 'Supplies'),
    ];

    for (var back = 5; back >= 1; back--) {
      final month = DateTime(now.year, now.month - back);
      final key = monthKey(month);
      for (final (uid, name, amount) in payers) {
        // Vikram and Karthik joined later.
        if (uid == 'r-vikram' && back > 3) continue;
        if (uid == 'r-karthik' && back > 2) continue;
        await entry(
          type: 'rent', amount: amount, category: 'monthly_rent',
          date: DateTime(month.year, month.month, 3 + back % 3),
          residentUid: uid, residentName: name, forMonth: key,
        );
      }
      if (back >= 3) {
        await entry(
          type: 'rent', amount: 8500, category: 'monthly_rent',
          date: DateTime(month.year, month.month, 4),
          residentUid: 'r-rohit', residentName: 'Rohit Das', forMonth: key,
        );
      }
      var day = 6;
      for (final (category, amount, note) in expenses) {
        await entry(
          type: 'expense', amount: amount + back * 350, category: category,
          date: DateTime(month.year, month.month, day), note: note,
        );
        day += 5;
      }
      if (back == 2) {
        await entry(
          type: 'expense', amount: 4200, category: 'maintenance',
          date: DateTime(month.year, month.month, 14),
          note: 'Geyser repair, 2nd floor',
        );
      }
    }

    // This month so far: Arjun paid part, Karthik hasn't paid yet.
    final thisMonth = monthStart(now);
    final thisKey = monthKey(thisMonth);
    // Never date a payment in the future, even early in the month.
    DateTime soFar(int day) =>
        DateTime(now.year, now.month, day < now.day ? day : now.day);
    await entry(
      type: 'rent', amount: 15000, category: 'monthly_rent', date: soFar(2),
      residentUid: 'r-rahul', residentName: 'Rahul Verma', forMonth: thisKey,
    );
    await entry(
      type: 'rent', amount: 8500, category: 'monthly_rent', date: soFar(3),
      residentUid: 'r-vikram', residentName: 'Vikram Rao', forMonth: thisKey,
    );
    await entry(
      type: 'rent', amount: 6000, category: 'monthly_rent', date: soFar(4),
      residentUid: tenantUid, residentName: 'Arjun Mehta', forMonth: thisKey,
      note: 'Part payment, rest by the 10th',
    );
    await entry(
      type: 'expense', amount: 16200, category: 'groceries', date: soFar(5),
      note: 'Monthly ration',
    );
    await entry(
      type: 'expense', amount: 7400, category: 'utilities', date: soFar(8),
      note: 'Electricity bill',
    );
    await entry(
      type: 'expense', amount: 2000, category: 'worker_advance',
      date: soFar(10), note: 'Advance to Ramesh',
    );

    // ---- tickets ----
    final tickets = db.collection(FirestorePaths.tickets(pgId));
    await tickets.doc('t-tap').set({
      'title': 'Bathroom tap is leaking',
      'description': 'The hot water tap in the attached bathroom drips all night.',
      'category': 'plumbing',
      'status': 'inProgress',
      'raisedBy': tenantUid,
      'raisedByName': 'Arjun Mehta',
      'roomNumber': '102',
      'assignedTo': staffUid,
      'assignedToName': 'Ramesh Kumar',
      'createdAt': ago(const Duration(days: 1, hours: 6)),
      'resolvedAt': null,
    });
    await tickets.doc('t-fan').set({
      'title': 'Ceiling fan making noise',
      'description': 'Rattles on high speed.',
      'category': 'electrical',
      'status': 'pending',
      'raisedBy': 'r-rahul',
      'raisedByName': 'Rahul Verma',
      'roomNumber': '101',
      'assignedTo': staffUid,
      'assignedToName': 'Ramesh Kumar',
      'createdAt': ago(const Duration(hours: 9)),
      'resolvedAt': null,
    });
    await tickets.doc('t-wifi').set({
      'title': 'Wi-Fi very slow on 2nd floor',
      'description': 'Keeps dropping in the evenings.',
      'category': 'internet',
      'status': 'pending',
      'raisedBy': 'r-karthik',
      'raisedByName': 'Karthik Iyer',
      'roomNumber': '201',
      'assignedTo': null,
      'assignedToName': null,
      'createdAt': ago(const Duration(hours: 3)),
      'resolvedAt': null,
    });
    await tickets.doc('t-clean').set({
      'title': 'Room cleaning missed on Monday',
      'description': '',
      'category': 'cleaning',
      'status': 'resolved',
      'raisedBy': tenantUid,
      'raisedByName': 'Arjun Mehta',
      'roomNumber': '102',
      'assignedTo': staffUid,
      'assignedToName': 'Ramesh Kumar',
      'createdAt': ago(const Duration(days: 6)),
      'resolvedAt': ago(const Duration(days: 5)),
    });

    // ---- notices ----
    final notices = db.collection(FirestorePaths.notices(pgId));
    await notices.add({
      'title': 'Water supply off on Sunday',
      'body': 'Tank cleaning from 10 AM to 1 PM. Please store water the night before.',
      'pinned': true,
      'createdAt': ago(const Duration(hours: 20)),
    });
    await notices.add({
      'title': 'Rent is due by the 5th',
      'body': 'Pay by UPI to sunrisepg@okhdfcbank and add your room number in the note.',
      'pinned': false,
      'createdAt': ago(const Duration(days: 4)),
    });
    await notices.add({
      'title': 'Festival dinner this Saturday',
      'body': 'Special menu in the dining hall from 8 PM. Everyone is welcome.',
      'pinned': false,
      'createdAt': ago(const Duration(days: 2)),
    });

    // ---- amenities ----
    final amenities = db.collection(FirestorePaths.amenities(pgId));
    await amenities.doc('washer-1').set({
      'name': 'Washing machine 1',
      'kind': 'washer',
      'inUse': true,
      'usedBy': 'r-vikram',
      'usedByName': 'Vikram Rao',
      'since': ago(const Duration(minutes: 25)),
    });
    for (final (id, name, kind) in const [
      ('washer-2', 'Washing machine 2', 'washer'),
      ('iron', 'Iron & board', 'iron'),
      ('tv', 'TV room', 'tv'),
      ('gym', 'Terrace gym', 'gym'),
    ]) {
      await amenities.doc(id).set({
        'name': name,
        'kind': kind,
        'inUse': false,
        'usedBy': null,
        'usedByName': null,
        'since': null,
      });
    }

    // ---- meals: a few opt-outs for today and tomorrow ----
    final today = dayKey(now);
    final tomorrow = dayKey(now.add(const Duration(days: 1)));
    Future<void> meal(String day, String uid, Map<String, Object?> data) =>
        db.doc(FirestorePaths.mealEntry(pgId, day, uid)).set({
          'breakfast': true,
          'lunch': true,
          'dinner': true,
          'lunchBox': false,
          'lunchBoxNote': null,
          'updatedAt': ago(const Duration(hours: 2)),
          ...data,
        });
    await meal(today, 'r-rahul',
        {'name': 'Rahul Verma', 'roomNumber': '101', 'dinner': false});
    await meal(tomorrow, 'r-vikram',
        {'name': 'Vikram Rao', 'roomNumber': '102', 'breakfast': false});
    await meal(tomorrow, 'r-karthik', {
      'name': 'Karthik Iyer',
      'roomNumber': '201',
      'lunch': false,
      'lunchBox': true,
      'lunchBoxNote': 'Leaving at 8 AM, no onion please',
    });

    // ---- entry & exit ----
    final logs = db.collection(FirestorePaths.entryExitLogs(pgId));
    for (final (uid, name, roomNo, dir, hours, note) in const [
      (tenantUid, 'Arjun Mehta', '102', 'back', 13, null),
      (tenantUid, 'Arjun Mehta', '102', 'out', 15, 'Dinner with friends'),
      ('r-rahul', 'Rahul Verma', '101', 'out', 4, 'Office'),
      ('r-karthik', 'Karthik Iyer', '201', 'back', 26, null),
      ('r-karthik', 'Karthik Iyer', '201', 'out', 30, 'Weekend at home'),
      (tenantUid, 'Arjun Mehta', '102', 'back', 38, null),
      (tenantUid, 'Arjun Mehta', '102', 'out', 47, null),
    ]) {
      await logs.add({
        'uid': uid,
        'name': name,
        'direction': dir,
        'roomNumber': roomNo,
        'note': note,
        'at': ago(Duration(hours: hours)),
      });
    }
  }
}
