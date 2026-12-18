/**
 * Gives one phone number the Super Admin role. Super Admin is the only
 * role no Cloud Function can grant, so the first one is set from here.
 *
 *   cd functions
 *   GOOGLE_APPLICATION_CREDENTIALS=path/to/service-account.json \
 *     node scripts/make-super-admin.js +919876543210
 *
 * The person signs in with that number afterwards (or taps "Refresh my
 * access" if they're already signed in).
 */
const admin = require("firebase-admin");

async function main() {
  const phone = process.argv[2];
  if (!/^\+91[6-9]\d{9}$/.test(phone ?? "")) {
    console.error("Usage: node scripts/make-super-admin.js +91XXXXXXXXXX");
    process.exit(1);
  }
  admin.initializeApp();
  let user;
  try {
    user = await admin.auth().getUserByPhoneNumber(phone);
  } catch (e) {
    if (e.code !== "auth/user-not-found") throw e;
    user = await admin.auth().createUser({ phoneNumber: phone });
  }
  await admin.auth().setCustomUserClaims(user.uid, { role: "superAdmin", pgIds: [] });
  console.log(`${phone} (${user.uid}) is now a Super Admin.`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
