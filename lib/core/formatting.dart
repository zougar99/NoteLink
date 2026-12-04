import 'package:intl/intl.dart';

/// Compact date label for cards and lists: time for today, "Yesterday",
/// month/day for the current year, full date otherwise.
String formatNoteDate(DateTime value) {
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime day = DateTime(value.year, value.month, value.day);
  final int days = today.difference(day).inDays;
  if (days == 0) {
    return DateFormat('HH:mm').format(value);
  }
  if (days == 1) {
    return 'Yesterday';
  }
  if (now.year == value.year) {
    return DateFormat('MMM d').format(value);
  }
  return DateFormat('MMM d, y').format(value);
}

/// Full timestamp shown in the editor details panel.
String formatFullDate(DateTime value) => DateFormat('MMM d, y · HH:mm').format(value);

/// Date only, used for grouping and dashboards.
String formatDayDate(DateTime value) => DateFormat('EEEE, MMMM d').format(value);

/// Word count for a plain markdown string.
int wordCount(String text) {
  final String trimmed = text.trim();
  if (trimmed.isEmpty) {
    return 0;
  }
  return trimmed.split(RegExp(r'\s+')).where((String word) => word.isNotEmpty).length;
}
