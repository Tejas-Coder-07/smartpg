import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_mode.dart';
import '../demo/demo_functions_api.dart';

/// Every Cloud Function the app calls. They live in functions/src/index.ts
/// and are deployed to Mumbai, close to the PGs they serve.
const functionsRegion = 'asia-south1';

/// Client for the callable functions — everything that changes someone's
/// role claim or touches more than one tenant document atomically goes
/// through here, never through a direct Firestore write.
class FunctionsApi {
  FunctionsApi(this._functions);

  /// Null only for the demo subclass, which overrides every call.
  final FirebaseFunctions? _functions;

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    final result = await _functions!.httpsCallable(name).call<Object?>(data);
    final value = result.data;
    return value is Map ? Map<String, dynamic>.from(value) : const {};
  }

  /// Super Admin: creates a PG and makes [adminPhone] its first admin.
  Future<String> provisionPg({
    required String name,
    required String address,
    required String adminPhone,
  }) async {
    final res = await _call('provisionPg', {
      'name': name,
      'address': address,
      'adminPhone': adminPhone,
    });
    return res['pgId'] as String? ?? '';
  }

  /// PG Admin: puts a pending resident in a bed and grants them access.
  Future<void> approveResident({
    required String pgId,
    required String residentUid,
    required String roomId,
    required String bedId,
    required List<String> addonIds,
  }) =>
      _call('approveResident', {
        'pgId': pgId,
        'residentUid': residentUid,
        'roomId': roomId,
        'bedId': bedId,
        'addonIds': addonIds,
      });

  Future<void> rejectResident({
    required String pgId,
    required String residentUid,
  }) =>
      _call('rejectResident', {'pgId': pgId, 'residentUid': residentUid});

  /// Frees the bed, marks the resident as left and removes their access.
  Future<void> moveOutResident({
    required String pgId,
    required String residentUid,
  }) =>
      _call('moveOutResident', {'pgId': pgId, 'residentUid': residentUid});

  Future<void> addStaffMember({
    required String pgId,
    required String phone,
    required String name,
    required String title,
  }) =>
      _call('addStaffMember', {
        'pgId': pgId,
        'phone': phone,
        'name': name,
        'title': title,
      });

  Future<void> removeStaffMember({
    required String pgId,
    required String staffUid,
  }) =>
      _call('removeStaffMember', {'pgId': pgId, 'staffUid': staffUid});

  /// Adds a second admin to a PG (two at most).
  Future<void> addCoAdmin({required String pgId, required String phone}) =>
      _call('addCoAdmin', {'pgId': pgId, 'phone': phone});
}

final functionsApiProvider = Provider<FunctionsApi>(
  (ref) => kDemoMode
      ? DemoFunctionsApi()
      : FunctionsApi(FirebaseFunctions.instanceFor(region: functionsRegion)),
);
