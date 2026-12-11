// Europe/Lisbon without a timezone database: WET (UTC+0) in winter, WEST (UTC+1) from
// 01:00 UTC on the last Sunday of March to 01:00 UTC on the last Sunday of October (EU rule).

DateTime _lastSundayAt1Utc(int year, int month) {
  final last = DateTime.utc(year, month + 1, 0); // last day of the month
  return DateTime.utc(year, month, last.day - (last.weekday % 7), 1);
}

Duration lisbonOffset(DateTime instant) {
  final u = instant.toUtc();
  final inSummer = !u.isBefore(_lastSundayAt1Utc(u.year, 3)) && u.isBefore(_lastSundayAt1Utc(u.year, 10));
  return inSummer ? const Duration(hours: 1) : Duration.zero;
}

/// Wall-clock time in Lisbon for an instant (returned as a UTC-flagged DateTime holding Lisbon fields).
DateTime toLisbon(DateTime instant) {
  final u = instant.toUtc();
  return u.add(lisbonOffset(u));
}

/// Today's date in Lisbon, as a local date-only DateTime.
DateTime lisbonToday(DateTime nowUtc) {
  final l = toLisbon(nowUtc);
  return DateTime(l.year, l.month, l.day);
}
