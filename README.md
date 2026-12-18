# SmartPG

Multi-tenant PG / hostel management: Flutter app, Firestore, Cloud
Functions. Runs out of the box in demo mode (see "Run it now"). Four roles (Super Admin, PG Admin, Resident, Staff), phone-OTP
sign-in, and every module from the PRD wired to Firestore — no "next build"
placeholders left.

## What's in the app

| Role | Screens |
|---|---|
| **PG Admin** | Dashboard with live stats · 4-step property setup (details + co-admin, rooms & beds, rent per sharing type, add-ons) · Rooms & vacancy · Ledger (rent + expenses, by month) · Monthly profit (6-month chart + category breakdown) · Join requests (approve into a specific bed) · Residents (record payment, move out) · Tickets (assign, progress, delete) · Meal counts (today / tomorrow, lunch boxes) · Staff (add by phone, on-shift status) · Notices · Amenities · Entry & exit log |
| **Resident** | Home with rent status + latest notice · Rent (due/paid, breakdown, UPI copy, history) · Meals (opt out per meal, locks at 8 PM) · Lunch box · Tickets (report + progress) · Amenities (take / release) · Entry & exit · Notice board · Find a PG + request a bed |
| **Staff** | Clock in/out · Assigned tasks (start / mark done) · All tasks |
| **Super Admin** | Platform stats · Provision a PG (by admin's phone) · Subscriptions · Platform metrics · PG detail (change plan / status) |

## Design system

- **Glass + floating layers.** Every screen sits on `AmbientBackground`
  (`lib/core/widgets/ambient_background.dart`): slow-drifting pools of
  light and two building silhouettes with lit windows, each layer moving at
  a different speed as you scroll. Content floats over it on frosted
  `GlassPanel`s; tappable ones are `GlassCard`s that tilt toward your
  finger or mouse in 3D, sink when pressed, and carry a glare that follows
  the pointer (`lib/core/widgets/glass.dart`).
- **Motion.** One entrance per screen — items rise out of the backdrop,
  tipped back in 3D, one after another (`Reveal`). Pages swing in like a
  door (`app_router.dart`). Numbers count up, charts grow, toasts drop in
  from the top. Everything respects the system "reduce motion" setting.
- **Type.** Bricolage Grotesque for headings and figures, Figtree for body
  text, via `google_fonts`. Colours stay on the original ledger green and
  turmeric; light and dark themes both supported.
- **Feedback.** `runAction` wraps every write: haptic tick + toast on
  success, plain-language error toast on failure. Toasts live on the root
  overlay so they're visible above sheets and dialogs.

## How navigation works

Every path is a constant in `lib/core/router/routes.dart`; `ModuleTile` and
`GlassCard` require an `onTap`, so a dead tile no longer compiles.

`SessionController` listens to `FirebaseAuth.idTokenChanges()`, reads the
`role`/`pgIds` claims once per token, and notifies the router. The router's
`redirect` is synchronous:

- signed out → `/auth/phone`
- signed in → the role's home (`Routes.homeFor`); any route belonging to
  another role bounces back home
- unknown paths → a 404 screen with "Take me home" and "Go back"

## The one architectural decision worth understanding

**Role and PG membership live in Firebase Auth custom claims, not in a
Firestore field.** Cloud Functions set `{role, pgIds}` at the moment they
should change; `firestore.rules` checks `request.auth.token.role` /
`pgIds` directly. Anything that changes a claim, or must touch several
tenant documents atomically, is a callable function:

| Function | Who | Does |
|---|---|---|
| `provisionPg` | Super Admin | Creates a PG, makes the given phone its admin |
| `addCoAdmin` | PG Admin | Second admin (max 2) |
| `approveResident` | PG Admin | Puts a pending resident in a bed, prices rent server-side, grants claim |
| `rejectResident` | PG Admin | Removes a pending request |
| `moveOutResident` | PG Admin | Frees the bed, keeps history, revokes access |
| `addStaffMember` / `removeStaffMember` | PG Admin | Staff by phone; open tickets return to unassigned on removal |
| `syncPgDirectory`, `syncRoomVacancy` | triggers | Keep the public `/pgDirectory` (what people search before joining) in step with each PG |

Functions run in `asia-south1` (Mumbai); the app calls the same region
(`lib/core/data/functions_api.dart`).

No query needs a composite index — lists are sorted on the device.

## Run it now (demo mode — no Firebase needed)

`lib/core/config/app_mode.dart` has one switch, `kDemoMode`, and it's on.

```
flutter pub get
flutter run
```

Type any 10-digit mobile number, pick who to sign in as, tap **Continue**.
No SMS code. All data lives in the app's memory, pre-filled with a sample
PG (Sunrise Residency), and resets when the app restarts.

| Sign in as | Lands on | Try |
|---|---|---|
| **Tenant** | Resident home (Arjun, room 102) | Rent (part-paid this month), meals, lunch box, raise a ticket, book the washing machine, log in/out |
| **PG owner** | Owner dashboard | Approve Neha's join request into a bed, record rent, add an expense, see profit, assign a ticket, add staff |
| **Staff** | Staff home (Ramesh) | Clock in, start and finish his assigned tasks |
| **Super admin** | Platform dashboard | All PGs, change a plan, provision a new PG |
| **New user** | Find a PG | Request a bed, then sign in as the owner, approve it, and sign back in with the same number as New user: you're a resident |

Changes carry across sign-outs while the app is open, so the flows above
work end to end. Staff an owner adds by phone number sign in with that
number as **New user**.

When you're ready for real accounts, set `kDemoMode = false` and follow
the steps below.

## Getting it running

You'll need the Flutter SDK (3.38+), Node 22 and the Firebase CLI.

1. `flutter create . --platforms=android,ios` — generates the platform
   folders without touching `lib/`.
2. **Android:** make sure `android/app/src/main/AndroidManifest.xml` has
   `<uses-permission android:name="android.permission.INTERNET"/>` (release
   builds need it for Firebase and fonts).
3. `dart pub global activate flutterfire_cli && flutterfire configure` —
   replaces the placeholder `lib/firebase_options.dart`.
4. `flutter pub get`
5. `firebase deploy --only firestore:rules`
6. `cd functions && npm install && npm run build && cd ..`, then
   `firebase deploy --only functions` (Blaze plan required).
7. Make yourself the first Super Admin:
   `cd functions && GOOGLE_APPLICATION_CREDENTIALS=key.json node scripts/make-super-admin.js +91XXXXXXXXXX`
8. `flutter run`, sign in with that number, and provision your first PG.

**Fonts offline:** `google_fonts` downloads Bricolage Grotesque and Figtree
on first launch and caches them. To ship them inside the app instead, add
the `.ttf` files under `assets/google_fonts/` and list that folder in
`pubspec.yaml` assets.

## Verification done on this pass

- `dart analyze --fatal-infos lib` — **no issues**, against Flutter stable
  and the exact package versions in `pubspec.yaml`.
- `tsc --noEmit` on `functions/` — **clean**.
- Route audit: every `Routes` constant resolves to a registered route,
  every navigation call targets one, and no button is wired to `null`
  outside loading states.

Not yet done: running on a device (no Flutter engine was available in the
build environment) and the Firestore rules emulator tests. Do a pass on a
real phone — especially a low-end Android — before shipping.

## Open items from the PRD

- Payment processor for subscription billing and resident auto-pay
  (Razorpay was suggested). Until then residents pay by UPI/cash and the
  admin records it in the ledger.
- Push notifications for the four scheduled jobs in `functions/src/index.ts`
  (rent reminders, meal counts, weekly review, monthly profit) — the jobs
  are still stubs because no device tokens are stored yet.
