import '../../../core/utils/api_date.dart';

class AmcContract {
  const AmcContract({
    required this.id,
    required this.title,
    required this.clientId,
    required this.clientName,
    this.clientEmail,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.value,
    required this.renewalReminderDays,
    required this.services,
    required this.nextServiceDate,
    required this.lastServiceDate,
    required this.serviceDate1,
    required this.serviceDate2,
    required this.serviceDate3,
    required this.serviceDate4,
    required this.serviceDate5,
    required this.serviceDate6,
    this.serviceDate7,
    this.serviceDate8,
    required this.pumps,
    this.plantId,
    this.plantLocation,
    this.region,
    this.contactPerson,
    this.contactPhone,
    this.contactEmail,
    this.nature,
    this.visitSync,
    this.daysLeft,
    this.poNumber,
    this.plantName,
    this.createdByName,
    this.visitCount,
    this.breakdownVisitCount,
    this.pumpsCount,
    this.perPumpPrice,
    this.totalPrice,
    this.gstPercent,
  });

  final String id;
  final String title;
  final int clientId;
  final String clientName;
  final String? clientEmail;
  final String status; // Active | Expiring Soon | Expired
  final String? startDate;
  final String? endDate;
  final num value;
  final int renewalReminderDays;
  final List<String> services;
  final String? nextServiceDate;
  final String? lastServiceDate;
  final String? serviceDate1;
  final String? serviceDate2;
  final String? serviceDate3;
  final String? serviceDate4;
  final String? serviceDate5;
  final String? serviceDate6;
  final String? serviceDate7;
  final String? serviceDate8;
  final List<AmcPump> pumps;
  final int? plantId;
  final String? plantLocation;
  final String? region;
  final String? contactPerson;
  final String? contactPhone;
  final String? contactEmail;

  /// Monthly | Bimonthly | Quarterly | Semester | Annually
  final String? nature;

  /// Only on create / update responses: what the AMC calendar changed.
  final VisitSync? visitSync;

  /// `service_date_1` … `service_date_8` as raw API values.
  List<String?> get rawServiceDates => [
    serviceDate1,
    serviceDate2,
    serviceDate3,
    serviceDate4,
    serviceDate5,
    serviceDate6,
    serviceDate7,
    serviceDate8,
  ];

  /// Planned visit dates 1…8 (null where not set).
  List<DateTime?> get serviceDays => rawServiceDates.map(apiDate).toList();
  final int? daysLeft; // json: days_left
  final String? poNumber; // json: po_number
  final String? plantName; // json: plant_name
  final String? createdByName; // json: created_by_name
  final int? visitCount; // json: visit_count
  final int? breakdownVisitCount; // json: breakdown_visit_count
  final int? pumpsCount; // json: pumps_count
  final num? perPumpPrice; // json: per_pump_price
  final num? totalPrice; // json: total_price
  final num? gstPercent; // json: gst_percent

  static AmcContract fromJson(Map<String, dynamic> json) {
    String s(Object? v) => v == null ? '' : v.toString();
    num n(Object? v) => v is num ? v : num.tryParse(s(v)) ?? 0;
    int i(Object? v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(s(v)) ?? 0;
    }

    int? iOrNull(Object? v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(s(v));
    }

    num? nOrNull(Object? v) {
      if (v == null) return null;
      if (v is num) return v;
      return num.tryParse(s(v));
    }

    List<dynamic> l(Object? v) => v is List ? v : const [];

    return AmcContract(
      id: s(json['id']),
      title: s(json['title']),
      clientId: i(json['client_id']),
      clientName: s(json['client_name']),
      clientEmail: (json['client_email'] as Object?)?.toString(),
      status: s(json['status']),
      startDate: json['start_date']?.toString(),
      endDate: json['end_date']?.toString(),
      value: n(json['value']),
      renewalReminderDays: i(json['renewal_reminder_days'] ?? 30),
      services: l(json['services']).map((e) => e.toString()).toList(),
      nextServiceDate: json['next_service_date']?.toString(),
      lastServiceDate: json['last_service_date']?.toString(),
      serviceDate1: json['service_date_1']?.toString(),
      serviceDate2: json['service_date_2']?.toString(),
      serviceDate3: json['service_date_3']?.toString(),
      serviceDate4: json['service_date_4']?.toString(),
      serviceDate5: json['service_date_5']?.toString(),
      serviceDate6: json['service_date_6']?.toString(),
      serviceDate7: json['service_date_7']?.toString(),
      serviceDate8: json['service_date_8']?.toString(),
      plantId: iOrNull(json['plant_id']),
      plantLocation: _blankToNull(json['plant_location']),
      region: _blankToNull(json['region']),
      contactPerson: _blankToNull(json['contact_person']),
      contactPhone: _blankToNull(json['contact_phone']),
      contactEmail: _blankToNull(json['contact_email']),
      nature: _blankToNull(json['nature']),
      visitSync: json['visit_sync'] is Map
          ? VisitSync.fromJson(
              (json['visit_sync'] as Map).map(
                (k, v) => MapEntry(k.toString(), v),
              ),
            )
          : null,
      pumps: l(json['pumps'])
          .whereType<Map>()
          .map(
            (e) => AmcPump.fromJson(e.map((k, v) => MapEntry(k.toString(), v))),
          )
          .toList(),
      daysLeft: iOrNull(json['days_left']),
      poNumber: (json['po_number'] as Object?)?.toString(),
      plantName: _blankToNull(json['plant_name']),
      createdByName: _blankToNull(json['created_by_name']),
      visitCount: iOrNull(json['visit_count']),
      breakdownVisitCount: iOrNull(json['breakdown_visit_count']),
      pumpsCount: iOrNull(json['pumps_count']),
      perPumpPrice: nOrNull(json['per_pump_price']),
      totalPrice: nOrNull(json['total_price']),
      gstPercent: nOrNull(json['gst_percent']),
    );
  }
}

String? _blankToNull(Object? v) {
  final text = v?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

class AmcPump {
  const AmcPump({
    required this.id,
    required this.serialNumber,
    required this.modelNumber,
    this.serviceDates = const [],
    this.breakdownDates = const [],
    this.nextService,
  });

  final int? id;
  final String serialNumber;
  final String modelNumber;

  /// Dates this pump was actually serviced, oldest first.
  final List<DateTime> serviceDates;
  final List<DateTime> breakdownDates;
  final DateTime? nextService;

  static AmcPump fromJson(Map<String, dynamic> json) {
    String s(Object? v) => v == null ? '' : v.toString();
    List<DateTime> dates(Object? v) =>
        v is List ? v.map(apiDate).whereType<DateTime>().toList() : const [];
    final id = json['id'];
    return AmcPump(
      id: id is num ? id.toInt() : int.tryParse(s(id)),
      serialNumber: s(json['serial_number']),
      modelNumber: s(json['model_number']),
      serviceDates: dates(json['service_dates']),
      breakdownDates: dates(json['breakdown_dates']),
      nextService: apiDate(json['next_service']),
    );
  }
}

/// `visit_sync` from AMC create / update / sync: what the AMC calendar
/// did to the Visit Schedule.
class VisitSync {
  const VisitSync({
    this.created = 0,
    this.updated = 0,
    this.removed = 0,
    this.contracts,
    this.failed = const [],
  });

  final int created;
  final int updated;
  final int removed;
  final int? contracts;
  final List<dynamic> failed;

  bool get isEmpty => created == 0 && updated == 0 && removed == 0;

  static VisitSync fromJson(Map<String, dynamic> j) {
    int i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    return VisitSync(
      created: i(j['created']),
      updated: i(j['updated']),
      removed: i(j['removed']),
      contracts: j['contracts'] == null ? null : i(j['contracts']),
      failed: j['failed'] is List ? j['failed'] as List : const [],
    );
  }

  /// e.g. "4 visits added to Visit Schedule, 1 moved".
  String describe() {
    String n(int c, String one) => '$c ${c == 1 ? one : '${one}s'}';
    final parts = <String>[
      if (created > 0) '${n(created, 'visit')} added to Visit Schedule',
      if (updated > 0) '${n(updated, 'visit')} moved',
      if (removed > 0) '${n(removed, 'visit')} removed',
    ];
    return parts.isEmpty
        ? 'Visit Schedule already up to date'
        : parts.join(', ');
  }
}
