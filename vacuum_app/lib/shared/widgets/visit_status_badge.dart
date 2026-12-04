import 'package:flutter/material.dart';

/// Badge for a visit's `visit_status` (Planned / Completed / Pending /
/// Rescheduled). Colours match the web app.
class VisitStatusBadge extends StatelessWidget {
  const VisitStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final String status;
  final bool compact;

  static const colors = <String, (Color, Color)>{
    'Completed': (Color(0xFFD1FAE5), Color(0xFF065F46)),
    'Planned': (Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
    'Rescheduled': (Color(0xFFFEF3C7), Color(0xFFB45309)),
    'Pending': (Color(0xFFFEE2E2), Color(0xFFB91C1C)),
  };

  static (Color, Color) colorsFor(String status) =>
      colors[status] ?? (const Color(0xFFF3F4F6), const Color(0xFF374151));

  @override
  Widget build(BuildContext context) {
    final c = colorsFor(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 10,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: c.$1,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.isEmpty ? '—' : status,
        style: TextStyle(
          color: c.$2,
          fontSize: compact ? 10 : 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
