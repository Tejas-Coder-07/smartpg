import * as admin from "firebase-admin";
import { setGlobalOptions } from "firebase-functions/v2";
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { onCall, HttpsError, CallableRequest } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";

admin.initializeApp();
const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;

const TIME_ZONE = "Asia/Kolkata";

// Mumbai — next to the PGs and their residents. The app calls functions in
// the same region (lib/core/data/functions_api.dart: functionsRegion).
setGlobalOptions({ region: "asia-south1" });

type Role = "superAdmin" | "pgAdmin" | "resident" | "staff";

// ---------------------------------------------------------------------
// Claims
// ---------------------------------------------------------------------

/**
 * Custom claims are the backbone of every rule in firestore.rules. They are
 * only ever set here, server-side — a client can never write its own role.
 *
 * Keeps any pgIds the user already holds *for the same role*, so a resident
 * who joins a second PG keeps access to the first. Switching role replaces
 * the PG list: a resident of PG A who becomes staff at PG B must not keep
 * resident access to A under a staff role. A Super Admin is never demoted
 * by accident.
 */
async function grantRole(uid: string, role: Role, pgIds: string[]) {
  const user = await admin.auth().getUser(uid);
  const claims = user.customClaims ?? {};
  const currentRole = claims.role as string | undefined;
  if (currentRole === "superAdmin" && role !== "superAdmin") {
    throw new HttpsError(
      "failed-precondition",
      "That number belongs to a SmartPG Super Admin and can't be given a PG role.",
    );
  }
  const existing =
    currentRole === role ? ((claims.pgIds as string[] | undefined) ?? []) : [];
  await admin.auth().setCustomUserClaims(uid, {
    role,
    pgIds: Array.from(new Set([...existing, ...pgIds])),
  });
}

/** Removes one PG from a user's claims; drops the role when none are left. */
async function revokePg(uid: string, pgId: string) {
  const user = await admin.auth().getUser(uid);
  const claims = user.customClaims ?? {};
  const remaining = ((claims.pgIds as string[] | undefined) ?? []).filter(
    (id) => id !== pgId,
  );
  await admin
    .auth()
    .setCustomUserClaims(
      uid,
      remaining.length === 0 ? {} : { role: claims.role, pgIds: remaining },
    );
}

// ---------------------------------------------------------------------
// Request guards
// ---------------------------------------------------------------------

function callerUid(request: CallableRequest): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in required.");
  return uid;
}

function requireSuperAdmin(request: CallableRequest): string {
  const uid = callerUid(request);
  if (request.auth?.token.role !== "superAdmin") {
    throw new HttpsError("permission-denied", "Only a Super Admin can do this.");
  }
  return uid;
}

function requirePgAdmin(request: CallableRequest, pgId: string): string {
  const uid = callerUid(request);
  const token = request.auth?.token;
  const pgIds = (token?.pgIds as string[] | undefined) ?? [];
  if (token?.role !== "pgAdmin" || !pgIds.includes(pgId)) {
    throw new HttpsError("permission-denied", "Only this PG's admin can do this.");
  }
  return uid;
}

function requireString(data: unknown, key: string, label: string): string {
  const value = (data as Record<string, unknown> | null)?.[key];
  if (typeof value !== "string" || value.trim() === "") {
    throw new HttpsError("invalid-argument", `${label} is required.`);
  }
  return value.trim();
}

/** Indian mobile in E.164: +91 followed by 10 digits starting 6–9. */
function requirePhone(data: unknown, key = "phone"): string {
  const phone = requireString(data, key, "Phone number").replace(/\s/g, "");
  if (!/^\+91[6-9]\d{9}$/.test(phone)) {
    throw new HttpsError(
      "invalid-argument",
      "Enter a 10-digit Indian mobile number.",
    );
  }
  return phone;
}

/**
 * The account for a phone number, created if this person has never signed
 * in. When they later sign in with OTP they land on this same uid — and
 * therefore on the role granted here.
 */
async function userForPhone(phoneNumber: string): Promise<admin.auth.UserRecord> {
  try {
    return await admin.auth().getUserByPhoneNumber(phoneNumber);
  } catch (e) {
    if ((e as { code?: string }).code === "auth/user-not-found") {
      return admin.auth().createUser({ phoneNumber });
    }
    throw e;
  }
}

// ---------------------------------------------------------------------
// Callable functions
// ---------------------------------------------------------------------

/** Super Admin provisions a new PG and hands it to its first admin. */
export const provisionPg = onCall(async (request) => {
  requireSuperAdmin(request);
  const name = requireString(request.data, "name", "PG name");
  const address = requireString(request.data, "address", "Address");
  const adminPhone = requirePhone(request.data, "adminPhone");

  const adminUser = await userForPhone(adminPhone);
  const role = adminUser.customClaims?.role as string | undefined;
  if (role === "resident" || role === "staff") {
    throw new HttpsError(
      "failed-precondition",
      `That number is already a ${role} at a PG. Use a different number for the admin.`,
    );
  }

  const pgRef = db.collection("pgs").doc();
  await pgRef.set({
    name,
    address,
    adminUids: [adminUser.uid],
    subscriptionPlan: "monthly",
    subscriptionStatus: "trial",
    rentBySharing: {},
    addons: [],
    upiId: null,
    createdAt: FieldValue.serverTimestamp(),
  });

  await grantRole(adminUser.uid, "pgAdmin", [pgRef.id]);
  return { pgId: pgRef.id };
});

/** A PG with two admins at most (PRD Section 4A). */
export const addCoAdmin = onCall(async (request) => {
  const pgId = requireString(request.data, "pgId", "PG");
  requirePgAdmin(request, pgId);
  const phone = requirePhone(request.data);

  const pgRef = db.doc(`pgs/${pgId}`);
  const pg = await pgRef.get();
  const adminUids = (pg.get("adminUids") as string[] | undefined) ?? [];
  if (adminUids.length >= 2) {
    throw new HttpsError("failed-precondition", "A PG can have two admins at most.");
  }
  const user = await userForPhone(phone);
  if (adminUids.includes(user.uid)) {
    throw new HttpsError("already-exists", "That number is already an admin here.");
  }
  const role = user.customClaims?.role as string | undefined;
  if (role === "resident" || role === "staff") {
    throw new HttpsError(
      "failed-precondition",
      `That number is a ${role} at a PG. Use a different number.`,
    );
  }
  await grantRole(user.uid, "pgAdmin", [pgId]);
  await pgRef.update({ adminUids: FieldValue.arrayUnion(user.uid) });
  return { ok: true };
});

/**
 * PG Admin approves a join request: puts the resident in a specific bed,
 * locks in their rent (room rent + chosen add-ons, priced server-side so a
 * client can't discount itself) and grants the resident claim.
 */
export const approveResident = onCall(async (request) => {
  const pgId = requireString(request.data, "pgId", "PG");
  requirePgAdmin(request, pgId);
  const residentUid = requireString(request.data, "residentUid", "Resident");
  const roomId = requireString(request.data, "roomId", "Room");
  const bedId = requireString(request.data, "bedId", "Bed");
  const addonIds = Array.isArray(request.data?.addonIds)
    ? (request.data.addonIds as unknown[]).filter(
        (a): a is string => typeof a === "string",
      )
    : [];

  const pgRef = db.doc(`pgs/${pgId}`);
  const residentRef = db.doc(`pgs/${pgId}/residents/${residentUid}`);
  const roomRef = db.doc(`pgs/${pgId}/rooms/${roomId}`);

  await db.runTransaction(async (tx) => {
    const [pg, resident, room] = await Promise.all([
      tx.get(pgRef),
      tx.get(residentRef),
      tx.get(roomRef),
    ]);
    if (!resident.exists || resident.get("status") !== "pending") {
      throw new HttpsError("failed-precondition", "This request is no longer pending.");
    }
    if (!room.exists) {
      throw new HttpsError("not-found", "That room no longer exists.");
    }
    const beds = (room.get("beds") as Array<Record<string, unknown>>) ?? [];
    const bed = beds.find((b) => b.bedId === bedId);
    if (!bed) throw new HttpsError("not-found", "That bed doesn't exist.");
    if (bed.residentUid) {
      throw new HttpsError("failed-precondition", "That bed was just taken. Pick another.");
    }

    const addons = (pg.get("addons") as Array<{ id: string; price: number }>) ?? [];
    const addonTotal = addons
      .filter((a) => addonIds.includes(a.id))
      .reduce((sum, a) => sum + (Number(a.price) || 0), 0);
    const baseRent = Number(room.get("baseRent")) || 0;
    const name = (resident.get("name") as string) ?? "Resident";

    tx.update(roomRef, {
      beds: beds.map((b) =>
        b.bedId === bedId ? { ...b, residentUid, residentName: name } : b,
      ),
    });
    tx.update(residentRef, {
      status: "active",
      roomId,
      roomNumber: room.get("roomNumber"),
      bedId,
      baseRent,
      addonIds,
      totalRent: baseRent + addonTotal,
      joinedAt: FieldValue.serverTimestamp(),
    });
  });

  await db
    .doc(`users/${residentUid}`)
    .set({ pendingJoin: FieldValue.delete() }, { merge: true });
  await grantRole(residentUid, "resident", [pgId]);
  return { ok: true };
});

/** PG Admin declines a join request. */
export const rejectResident = onCall(async (request) => {
  const pgId = requireString(request.data, "pgId", "PG");
  requirePgAdmin(request, pgId);
  const residentUid = requireString(request.data, "residentUid", "Resident");
  const ref = db.doc(`pgs/${pgId}/residents/${residentUid}`);
  const snap = await ref.get();
  if (!snap.exists || snap.get("status") !== "pending") {
    throw new HttpsError("failed-precondition", "This request is no longer pending.");
  }
  await ref.delete();
  await db
    .doc(`users/${residentUid}`)
    .set({ pendingJoin: FieldValue.delete() }, { merge: true });
  return { ok: true };
});

/** Frees the bed, keeps the record as `left` and removes the resident's access. */
export const moveOutResident = onCall(async (request) => {
  const pgId = requireString(request.data, "pgId", "PG");
  requirePgAdmin(request, pgId);
  const residentUid = requireString(request.data, "residentUid", "Resident");
  const residentRef = db.doc(`pgs/${pgId}/residents/${residentUid}`);

  await db.runTransaction(async (tx) => {
    const resident = await tx.get(residentRef);
    if (!resident.exists || resident.get("status") !== "active") {
      throw new HttpsError("failed-precondition", "This resident isn't currently staying here.");
    }
    const roomId = resident.get("roomId") as string | undefined;
    if (roomId) {
      const roomRef = db.doc(`pgs/${pgId}/rooms/${roomId}`);
      const room = await tx.get(roomRef);
      if (room.exists) {
        const beds = (room.get("beds") as Array<Record<string, unknown>>) ?? [];
        tx.update(roomRef, {
          beds: beds.map((b) =>
            b.residentUid === residentUid
              ? { ...b, residentUid: null, residentName: null }
              : b,
          ),
        });
      }
    }
    tx.update(residentRef, {
      status: "left",
      roomId: null,
      roomNumber: null,
      bedId: null,
      leftAt: FieldValue.serverTimestamp(),
    });
  });

  await revokePg(residentUid, pgId);
  return { ok: true };
});

/** PG Admin adds a staff member by phone -> grants the staff claim. */
export const addStaffMember = onCall(async (request) => {
  const pgId = requireString(request.data, "pgId", "PG");
  requirePgAdmin(request, pgId);
  const phone = requirePhone(request.data);
  const name = requireString(request.data, "name", "Name");
  const title = requireString(request.data, "title", "Role");

  const user = await userForPhone(phone);
  const role = user.customClaims?.role as string | undefined;
  if (role === "pgAdmin" || role === "resident") {
    throw new HttpsError(
      "failed-precondition",
      `That number is already a ${role === "pgAdmin" ? "PG admin" : "resident"}. Use a different number.`,
    );
  }
  await grantRole(user.uid, "staff", [pgId]);
  await db.doc(`pgs/${pgId}/staff/${user.uid}`).set({
    name,
    phone,
    title,
    clockedIn: false,
    lastClockAt: null,
    addedAt: FieldValue.serverTimestamp(),
  });
  return { ok: true, staffUid: user.uid };
});

/** Removes a staff member, hands their open tickets back to the admin. */
export const removeStaffMember = onCall(async (request) => {
  const pgId = requireString(request.data, "pgId", "PG");
  requirePgAdmin(request, pgId);
  const staffUid = requireString(request.data, "staffUid", "Staff member");

  const open = await db
    .collection(`pgs/${pgId}/tickets`)
    .where("assignedTo", "==", staffUid)
    .get();
  const batch = db.batch();
  for (const t of open.docs) {
    if (t.get("status") !== "resolved") {
      batch.update(t.ref, { assignedTo: null, assignedToName: null });
    }
  }
  batch.delete(db.doc(`pgs/${pgId}/staff/${staffUid}`));
  await batch.commit();
  await revokePg(staffUid, pgId);
  return { ok: true };
});

// ---------------------------------------------------------------------
// Public directory sync — what people search before they've joined
// ---------------------------------------------------------------------

/** Mirrors a PG's public fields into /pgDirectory whenever it changes. */
export const syncPgDirectory = onDocumentWritten("pgs/{pgId}", async (event) => {
  const pgId = event.params.pgId;
  const after = event.data?.after;
  const listing = db.doc(`pgDirectory/${pgId}`);
  if (!after?.exists) {
    await listing.delete();
    return;
  }
  const status = after.get("subscriptionStatus") as string | undefined;
  if (status === "cancelled") {
    await listing.delete();
    return;
  }
  const addons = (after.get("addons") as Array<{ name: string }>) ?? [];
  await listing.set(
    {
      name: after.get("name") ?? "",
      address: after.get("address") ?? "",
      rentBySharing: after.get("rentBySharing") ?? {},
      addonNames: addons.map((a) => a.name),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
});

/** Keeps the listing's vacancy count live as rooms and beds change. */
export const syncRoomVacancy = onDocumentWritten(
  "pgs/{pgId}/rooms/{roomId}",
  async (event) => {
    const pgId = event.params.pgId;
    const pg = await db.doc(`pgs/${pgId}`).get();
    if (!pg.exists || pg.get("subscriptionStatus") === "cancelled") return;
    const rooms = await db.collection(`pgs/${pgId}/rooms`).get();
    let total = 0;
    let vacant = 0;
    for (const room of rooms.docs) {
      const beds = (room.get("beds") as Array<{ residentUid?: string | null }>) ?? [];
      total += beds.length;
      vacant += beds.filter((b) => !b.residentUid).length;
    }
    await db
      .doc(`pgDirectory/${pgId}`)
      .set({ totalBeds: total, vacantBeds: vacant }, { merge: true });
  },
);

// ---------------------------------------------------------------------
// Scheduled jobs (PRD Section 7) — all stubs; wire up the TODOs next.
// ---------------------------------------------------------------------

/** Reminds a resident 2 days before their rent is due. */
export const rentReminders = onSchedule(
  { schedule: "every day 09:00", timeZone: TIME_ZONE },
  async () => {
    // TODO: collectionGroup query over `residents` for dueDate in 2 days,
    // send via Cloud Messaging.
  },
);

/** Compiles tomorrow's meal counts per PG for the kitchen. */
export const compileMealCounts = onSchedule(
  { schedule: "every day 20:00", timeZone: TIME_ZONE },
  async () => {
    // TODO: aggregate pgs/{pgId}/mealAttendance/{tomorrow}/entries per pg,
    // notify the admin with the headcount.
  },
);

/** Weekly prompt asking residents to rate food and cleanliness. */
export const weeklyReviewPrompt = onSchedule(
  { schedule: "every monday 10:00", timeZone: TIME_ZONE },
  async () => {
    // TODO: push notification per pg asking active residents to rate the
    // past week.
  },
);

/** On the 1st of each month: (rent + add-ons collected) - expenses, per PG. */
export const monthlyProfitCalc = onSchedule(
  { schedule: "30 0 1 * *", timeZone: TIME_ZONE },
  async () => {
    // TODO: sum last month's `ledger` entries by type per pg, write the
    // result somewhere the EOM dashboard reads from (e.g.
    // pgs/{pgId}/profitSummaries/{yyyy-mm}).
  },
);
