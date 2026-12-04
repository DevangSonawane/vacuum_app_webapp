import '../../../core/utils/api_date.dart';
import 'amc_contract.dart';

/// GET /api/amc/calendar
class AmcCalendar {
  const AmcCalendar({
    required this.year,
    required this.period,
    required this.summary,
    required this.rows,
  });

  final int year;
  final CalendarPeriod period;
  final CalendarSummary summary;
  final List<AmcCalendarRow> rows;

  static AmcCalendar fromJson(Map<String, dynamic> j) {
    return AmcCalendar(
      year: _i(j['year']),
      period: CalendarPeriod.fromJson(_m(j['period'])),
      summary: CalendarSummary.fromJson(_m(j['summary'])),
      rows: _l(
        j['data'],
      ).whereType<Map>().map((e) => AmcCalendarRow.fromJson(_m(e))).toList(),
    );
  }
}

class CalendarMonth {
  const CalendarMonth({required this.y, required this.m, required this.label});
  final int y;
  final int m;
  final String label;
}

class CalendarPeriod {
  const CalendarPeriod({
    required this.fy,
    required this.start,
    required this.end,
    required this.label,
    required this.months,
  });

  final bool fy;
  final DateTime? start;
  final DateTime? end;
  final String label;
  final List<CalendarMonth> months;

  static CalendarPeriod fromJson(Map<String, dynamic> j) {
    return CalendarPeriod(
      fy: j['fy'] == true,
      start: apiDate(j['start']),
      end: apiDate(j['end']),
      label: (j['label'] ?? '').toString(),
      months: _l(j['months'])
          .whereType<Map>()
          .map(
            (e) => CalendarMonth(
              y: _i(e['y']),
              m: _i(e['m']),
              label: (e['label'] ?? '').toString(),
            ),
          )
          .toList(),
    );
  }
}

class CalendarSummary {
  const CalendarSummary({
    this.contracts = 0,
    this.clients = 0,
    this.plants = 0,
    this.pumps = 0,
    this.visits = 0,
    this.byStatus = const {},
  });

  final int contracts;
  final int clients;
  final int plants;
  final int pumps;
  final int visits;
  final Map<String, int> byStatus;

  static CalendarSummary fromJson(Map<String, dynamic> j) {
    return CalendarSummary(
      contracts: _i(j['contracts']),
      clients: _i(j['clients']),
      plants: _i(j['plants']),
      pumps: _i(j['pumps']),
      visits: _i(j['visits']),
      byStatus: {
        for (final e in _m(j['by_status']).entries) e.key: _i(e.value),
      },
    );
  }
}

class AmcCalendarRow {
  const AmcCalendarRow({
    required this.id,
    required this.clientId,
    required this.clientName,
    this.plantId,
    this.plantName,
    this.plantLocation,
    this.region,
    this.contactPerson,
    this.contactPhone,
    required this.title,
    required this.status,
    this.nature,
    this.startDate,
    this.endDate,
    this.daysLeft,
    required this.registerStatus,
    this.visitCount = 0,
    this.pumpsCount = 0,
    this.nextPlanned,
    this.pumps = const [],
    this.visits = const [],
  });

  final String id;
  final int clientId;
  final String clientName;
  final int? plantId;
  final String? plantName;
  final String? plantLocation;
  final String? region;
  final String? contactPerson;
  final String? contactPhone;
  final String title;
  final String status;
  final String? nature;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? daysLeft;

  /// Expired | About To Expire | On Time
  final String registerStatus;
  final int visitCount;
  final int pumpsCount;
  final DateTime? nextPlanned;
  final List<AmcPump> pumps;
  final List<CalendarVisit> visits;

  static AmcCalendarRow fromJson(Map<String, dynamic> j) {
    return AmcCalendarRow(
      id: (j['id'] ?? '').toString(),
      clientId: _i(j['client_id']),
      clientName: (j['client_name'] ?? '').toString(),
      plantId: _ni(j['plant_id']),
      plantName: _s(j['plant_name']),
      plantLocation: _s(j['plant_location']),
      region: _s(j['region']),
      contactPerson: _s(j['contact_person']),
      contactPhone: _s(j['contact_phone']),
      title: (j['title'] ?? '').toString(),
      status: (j['status'] ?? '').toString(),
      nature: _s(j['nature']),
      startDate: apiDate(j['start_date']),
      endDate: apiDate(j['end_date']),
      daysLeft: _ni(j['days_left']),
      registerStatus: (j['register_status'] ?? '').toString(),
      visitCount: _i(j['visit_count']),
      pumpsCount: _i(j['pumps_count']),
      nextPlanned: apiDate(j['next_planned']),
      pumps: _l(
        j['pumps'],
      ).whereType<Map>().map((e) => AmcPump.fromJson(_m(e))).toList(),
      visits: _l(
        j['visits'],
      ).whereType<Map>().map((e) => CalendarVisit.fromJson(_m(e))).toList(),
    );
  }

  List<CalendarVisit> visitsIn(int year, int month) => visits
      .where(
        (v) =>
            v.visitDate != null &&
            v.visitDate!.year == year &&
            v.visitDate!.month == month,
      )
      .toList();
}

class CalendarVisit {
  const CalendarVisit({
    this.id,
    this.amcVisitNo,
    this.visitDate,
    required this.visitStatus,
    this.status,
    this.category,
    this.technicianNames,
    this.hasReport = false,
    this.remarks,
    this.unsynced = false,
  });

  /// Null when the date isn't on the Visit Schedule yet ([unsynced]).
  final String? id;
  final int? amcVisitNo;
  final DateTime? visitDate;
  final String visitStatus;
  final String? status;
  final String? category;
  final String? technicianNames;
  final bool hasReport;
  final String? remarks;
  final bool unsynced;

  static CalendarVisit fromJson(Map<String, dynamic> j) {
    return CalendarVisit(
      id: _s(j['id']),
      amcVisitNo: _ni(j['amc_visit_no']),
      visitDate: apiDate(j['visit_date']),
      visitStatus: _s(j['visit_status']) ?? 'Planned',
      status: _s(j['status']),
      category: _s(j['category']),
      technicianNames: _s(j['technician_names']),
      hasReport: j['has_report'] == true,
      remarks: _s(j['remarks']),
      unsynced: j['unsynced'] == true || j['id'] == null,
    );
  }
}

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
int? _ni(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
String? _s(Object? v) {
  final t = v?.toString().trim() ?? '';
  return t.isEmpty ? null : t;
}

List<dynamic> _l(Object? v) => v is List ? v : const [];
Map<String, dynamic> _m(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return <String, dynamic>{};
}
