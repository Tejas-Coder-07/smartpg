import 'package:cloud_firestore/cloud_firestore.dart';

import 'read_helpers.dart';

enum SubscriptionPlan { monthly, yearly }

enum SubscriptionStatus { trial, active, pastDue, cancelled }

extension SubscriptionLabels on SubscriptionStatus {
  String get label => switch (this) {
        SubscriptionStatus.trial => 'Trial',
        SubscriptionStatus.active => 'Active',
        SubscriptionStatus.pastDue => 'Payment due',
        SubscriptionStatus.cancelled => 'Cancelled',
      };
}

extension PlanLabels on SubscriptionPlan {
  String get label => switch (this) {
        SubscriptionPlan.monthly => 'Monthly',
        SubscriptionPlan.yearly => 'Yearly',
      };
}

/// An optional extra a resident pays for on top of rent (meals, laundry,
/// Wi-Fi). Stored inline on the PG document.
class Addon {
  const Addon({required this.id, required this.name, required this.price});

  final String id;
  final String name;
  final double price; // per month

  factory Addon.fromMap(Map<String, dynamic> map) => Addon(
        id: readString(map['id']),
        name: readString(map['name']),
        price: readDouble(map['price']),
      );

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'price': price};
}

/// Lives at /pgs/{pgId} — the tenant root. Everything else (rooms,
/// residents, ledger, tickets...) is a subcollection under this document,
/// which is what makes per-PG isolation a single security rule rather than
/// a query filter every client call has to remember to apply.
class Pg {
  const Pg({
    required this.id,
    required this.name,
    required this.address,
    required this.adminUids,
    required this.plan,
    required this.status,
    required this.createdAt,
    this.rentBySharing = const {},
    this.addons = const [],
    this.upiId,
    this.renewsAt,
  });

  final String id;
  final String name;
  final String address;
  final List<String> adminUids; // max 2, enforced by the addCoAdmin function
  final SubscriptionPlan plan;
  final SubscriptionStatus status;
  final DateTime createdAt;

  /// Monthly base rent per sharing type: {"single": 12000, "double": 8500}.
  final Map<String, double> rentBySharing;
  final List<Addon> addons;

  /// Where residents send rent, shown on their Rent screen.
  final String? upiId;
  final DateTime? renewsAt;

  factory Pg.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return Pg(
      id: doc.id,
      name: readString(data['name'], 'Unnamed PG'),
      address: readString(data['address']),
      adminUids: readStrings(data['adminUids']),
      plan: readEnum(
        SubscriptionPlan.values,
        data['subscriptionPlan'],
        SubscriptionPlan.monthly,
      ),
      status: readEnum(
        SubscriptionStatus.values,
        data['subscriptionStatus'],
        SubscriptionStatus.trial,
      ),
      createdAt: readTime(data['createdAt']) ?? DateTime.now(),
      rentBySharing: readMap(data['rentBySharing'])
          .map((k, v) => MapEntry(k, readDouble(v))),
      addons: (data['addons'] is List ? data['addons'] as List : const [])
          .whereType<Map>()
          .map((m) => Addon.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      upiId: readOptString(data['upiId']),
      renewsAt: readTime(data['renewsAt']),
    );
  }

  /// Lowest base rent, for "from ₹…" labels. Null when none is set.
  double? get startingRent {
    final rents = rentBySharing.values.where((r) => r > 0);
    if (rents.isEmpty) return null;
    return rents.reduce((a, b) => a < b ? a : b);
  }
}

/// Public, read-only card for a PG at /pgDirectory/{pgId}. Kept in sync by
/// a Cloud Function so people who haven't joined yet can search — they
/// can't read /pgs itself.
class PgListing {
  const PgListing({
    required this.pgId,
    required this.name,
    required this.address,
    required this.rentBySharing,
    required this.vacantBeds,
    required this.totalBeds,
    required this.addonNames,
  });

  final String pgId;
  final String name;
  final String address;
  final Map<String, double> rentBySharing;
  final int vacantBeds;
  final int totalBeds;
  final List<String> addonNames;

  factory PgListing.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return PgListing(
      pgId: doc.id,
      name: readString(data['name'], 'Unnamed PG'),
      address: readString(data['address']),
      rentBySharing: readMap(data['rentBySharing'])
          .map((k, v) => MapEntry(k, readDouble(v))),
      vacantBeds: readInt(data['vacantBeds']),
      totalBeds: readInt(data['totalBeds']),
      addonNames: readStrings(data['addonNames']),
    );
  }

  double? get startingRent {
    final rents = rentBySharing.values.where((r) => r > 0);
    if (rents.isEmpty) return null;
    return rents.reduce((a, b) => a < b ? a : b);
  }
}
