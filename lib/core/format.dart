const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `820 B`, `12 KB` or `3.4 MB`.
String formatBytes(int bytes) => bytes < 1024
    ? '$bytes B'
    : bytes < 1024 * 1024
    ? '${(bytes / 1024).round()} KB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

/// `14:05`, in local time.
String formatTime(DateTime date) {
  final local = date.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.hour)}:${two(local.minute)}';
}

/// `Mar 4, 2026`, in local time.
String formatDate(DateTime date) {
  final local = date.toLocal();
  return '${_months[local.month - 1]} ${local.day}, ${local.year}';
}

/// `Mar 4, 2026 · 14:05`; empty without a date.
String formatDateTime(DateTime? date) =>
    date == null ? '' : '${formatDate(date)} · ${formatTime(date)}';

/// `Today`, `Yesterday` or the date.
String formatDay(DateTime? date, {DateTime? now}) {
  if (date == null) return 'No date';
  final local = date.toLocal();
  final today = now ?? DateTime.now();
  bool isDay(int daysAgo) {
    final day = DateTime(today.year, today.month, today.day - daysAgo);
    return local.year == day.year &&
        local.month == day.month &&
        local.day == day.day;
  }

  if (isDay(0)) return 'Today';
  if (isDay(1)) return 'Yesterday';
  return formatDate(date);
}
