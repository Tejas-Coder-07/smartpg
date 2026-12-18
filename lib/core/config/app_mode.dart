/// One switch for how the app runs.
///
/// `true` (demo mode, for now):
///   - Sign in with just a phone number — no SMS code.
///   - No Firebase needed. All data lives in the app's memory, filled with
///     a sample PG (rooms, residents, rent, tickets, meals…) so every
///     screen has something real to show. Changes you make work while the
///     app is open and reset when it restarts.
///
/// `false` (live mode, later):
///   - Real phone OTP through Firebase Auth, real Firestore and Cloud
///     Functions. Run `flutterfire configure` first (see README.md).
const bool kDemoMode = true;

/// Frosted-glass blur on panels, sheets and toasts.
///
/// Off: some phones' graphics chips draw a blank or black screen when a
/// screen has blur on it, even though the same build works on an emulator.
/// Panels keep their translucent fill, so the design still reads without
/// it. Turn it back on only after testing on the phones you care about.
const bool kGlassBlur = false;
