import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../localization/language_service.dart';
import '../../data/services/tracker_service.dart';

const List<String> kZones = ['North', 'South', 'East', 'West'];

/// Validates that a station name contains letters (rejects numbers-only names).
bool isValidStationName(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;
  return RegExp(r'[a-zA-Z\u0B80-\u0BFF]').hasMatch(trimmed);
}

/// Normalizes a phone number to its trailing 10 digits for duplicate comparison.
String normalizePhoneNumber(String raw) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length > 10 && digits.startsWith('91')) {
    digits = digits.substring(2);
  }
  return digits;
}

/// Converts any ISO-8601 / MySQL timestamp string into readable IST (UTC+05:30).
String formatIstTimestamp(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return '';

  DateTime? parsed = DateTime.tryParse(text);
  parsed ??= DateTime.tryParse(text.replaceFirst(' ', 'T'));
  if (parsed == null) return text;

  final ist = parsed.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${DateFormat('dd MMM yyyy, hh:mm a').format(ist)} IST';
}

/// Prompts the user to confirm before clearing their active session and logging out.
Future<void> confirmAndLogout({
  required BuildContext context,
  required TrackerService tracker,
  required Widget Function() loginScreenBuilder,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          const Icon(Icons.logout, color: Colors.redAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              LanguageService().isTamil ? 'வெளியேற்றத்தை உறுதிப்படுத்துக' : 'Confirm Logout',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Text(
        LanguageService().isTamil
            ? 'உங்கள் தற்போதைய அமர்விலிருந்து வெளியேற விரும்புகிறீர்களா?'
            : 'Are you sure you want to log out of your current session?',
        style: const TextStyle(fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('cancel')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('logout')),
        ),
      ],
    ),
  );

  if (confirmed == true && context.mounted) {
    await tracker.clearLoginSession();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => loginScreenBuilder()),
      (route) => false,
    );
  }
}
