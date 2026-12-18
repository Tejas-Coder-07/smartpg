/// India-first phone helpers. SmartPG targets Indian PGs (all scheduled jobs
/// run in Asia/Kolkata), so the entry screen takes a 10-digit mobile number
/// and these turn it into the E.164 form Firebase Phone Auth requires.
abstract final class PhoneFormat {
  static const countryCode = '+91';

  /// Indian mobile numbers are 10 digits starting 6–9.
  static final _mobile = RegExp(r'^[6-9]\d{9}$');

  static String digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

  /// Returns an error message, or null if [nationalNumber] is valid.
  static String? validate(String nationalNumber) {
    final digits = digitsOnly(nationalNumber);
    if (digits.isEmpty) return 'Enter your mobile number';
    if (digits.length != 10) return 'Mobile numbers are 10 digits';
    if (!_mobile.hasMatch(digits)) return 'That doesn\'t look like a mobile number';
    return null;
  }

  static String toE164(String nationalNumber) =>
      '$countryCode${digitsOnly(nationalNumber)}';

  /// "+919876543210" -> "+91 98765 43210". Leaves other formats untouched.
  static String pretty(String e164) {
    final match = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(e164);
    if (match == null) return e164;
    return '+91 ${match.group(1)} ${match.group(2)}';
  }
}
