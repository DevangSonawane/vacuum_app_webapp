/// Date helpers for the VDTI API.
///
/// The API returns dates in two shapes:
///  * plain dates (`"2026-06-15"`): computed fields such as calendar
///    `visit_date`, `serviced_on`, `service_dates`, `next_service`.
///  * timestamps for local midnight (`"2026-06-14T18:30:00.000Z"`): most
///    database date columns (`scheduled_date`, `start_date`, `service_date_N`…).
///
/// Timestamps must be converted to local time before taking the date part,
/// otherwise in India the date shows as the previous day. Never use
/// `substring(0, 10)` on API dates; use [apiDate] instead.
library;

DateTime? apiDate(Object? value) {
  if (value == null) return null;
  final v = value.toString().trim();
  if (v.isEmpty) return null;
  final parsed = DateTime.tryParse(v);
  if (parsed == null) return null;
  final d = v.length == 10 ? parsed : parsed.toLocal();
  return DateTime(d.year, d.month, d.day);
}

/// `YYYY-MM-DD`, the format the API expects for every date we send.
String toApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

/// `DD/MM/YYYY`, the format the office uses on screen.
String fmtDmy(DateTime? d, {String empty = '—'}) {
  if (d == null) return empty;
  return '${_two(d.day)}/${_two(d.month)}/${d.year.toString().padLeft(4, '0')}';
}

/// Formats a raw API date value as `DD/MM/YYYY`.
String fmtApiDate(Object? value, {String empty = '—'}) =>
    fmtDmy(apiDate(value), empty: empty);

/// Parses a typed `DD/MM/YYYY` (also accepts `-` or `.` separators and
/// `YYYY-MM-DD`). Returns null for anything that is not a real date.
DateTime? parseDmy(String input) {
  final t = input.trim();
  if (t.isEmpty) return null;
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(t);
  final dmy = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})$').firstMatch(t);
  int y, m, d;
  if (iso != null) {
    y = int.parse(iso.group(1)!);
    m = int.parse(iso.group(2)!);
    d = int.parse(iso.group(3)!);
  } else if (dmy != null) {
    d = int.parse(dmy.group(1)!);
    m = int.parse(dmy.group(2)!);
    y = int.parse(dmy.group(3)!);
  } else {
    return null;
  }
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final date = DateTime(y, m, d);
  // Reject roll-overs like 31/02/2026.
  if (date.month != m || date.day != d) return null;
  return date;
}

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String _two(int v) => v.toString().padLeft(2, '0');
