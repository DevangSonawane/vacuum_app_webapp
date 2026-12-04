import '../../../core/utils/api_date.dart';

class Job {
  const Job({
    required this.id,
    required this.title,
    required this.status,
    required this.priority,
    required this.category,
    required this.clientName,
    required this.technicianName,
    required this.amount,
    required this.raisedDate,
    required this.scheduledDate,
    required this.startDate,
    required this.endDate,
    required this.closedDate,
    required this.description,
    this.clientId,
    this.technicianId,
    this.amcId,
    this.amcPlantName,
    this.amcTitle,
    this.plantId,
    this.plantName,
    this.plantLocation,
    this.contactPerson,
    this.contactPhone,
    this.remarks,
    this.visitStatus = 'Planned',
    this.visitStatusSet,
    this.amcVisitNo,
    this.originalVisitDate,
    this.technicians = const [],
    this.images = const [],
    this.reports = const [],
    this.amcPumps = const [],
    this.servicedPumps = const {},
  });

  final String id;
  final String title;
  final String status; // Raised | Assigned | In Progress | Closed
  final String priority; // Low | Medium | High | Critical
  final String category;
  final String clientName;
  final String technicianName;
  final num amount;
  final String? raisedDate;
  final String? scheduledDate;
  final String? startDate;
  final String? endDate;
  final String? closedDate;
  final String description;
  final int? clientId;
  final int? technicianId;
  final String? amcId; // json: amc_id
  final String? amcPlantName; // json: amc_plant_name
  final String? amcTitle; // json: amc_title
  final int? plantId;
  final String? plantName;
  final String? plantLocation; // mandatory on every visit
  final String? contactPerson; // "Client User Name", mandatory
  final String? contactPhone;
  final String? remarks;

  /// Effective visit status (already includes the automatic
  /// Completed / Pending rules). Show this one.
  final String visitStatus;

  /// Stored visit status, before the automatic rules. Pre-fills edit forms.
  final String? visitStatusSet;

  /// 1–8 for visits generated from the AMC calendar.
  final int? amcVisitNo;
  final String? originalVisitDate;
  final List<JobTechnician> technicians;
  final List<JobImage> images;
  final List<JobReport> reports;

  /// Only from GET /jobs/:id.
  final List<JobAmcPump> amcPumps;

  /// pump_id → serviced_on, only from GET /jobs/:id.
  final Map<int, DateTime> servicedPumps;

  DateTime? get scheduledDay => apiDate(scheduledDate);
  DateTime? get startDay => apiDate(startDate);
  DateTime? get endDay => apiDate(endDate);
  DateTime? get originalVisitDay => apiDate(originalVisitDate);

  /// The day the visit happens (single date, or the start of a range).
  DateTime? get visitDay => scheduledDay ?? startDay;

  bool get isAmcCalendarVisit => amcVisitNo != null && (amcId ?? '').isNotEmpty;

  /// Plant name from the visit, falling back to the linked AMC's plant.
  String get displayPlantName {
    final p = (plantName ?? '').trim();
    if (p.isNotEmpty) return p;
    return (amcPlantName ?? '').trim();
  }

  /// Client name with the AMC plant appended, e.g. "Acme (Plant: Pune)".
  String get clientDisplayName {
    final client = clientName.trim();
    final plant = displayPlantName;
    if (plant.isEmpty) return client;
    if (client.isEmpty) return 'Plant: $plant';
    return '$client (Plant: $plant)';
  }

  String get technicianDisplayName {
    final names = technicians
        .map((t) => t.name.trim())
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    if (names.isNotEmpty) return names.join(', ');
    return technicianName.trim();
  }

  static Job fromJson(Map<String, dynamic> json) {
    String s(Object? v) => v == null ? '' : v.toString();
    String? ns(Object? v) {
      final t = s(v).trim();
      return t.isEmpty ? null : t;
    }

    int? ni(Object? v) => v is num ? v.toInt() : int.tryParse(s(v));
    num n(Object? v) => v is num ? v : num.tryParse(s(v)) ?? 0;
    List<dynamic> l(Object? v) => v is List ? v : const [];
    Map<String, dynamic> m(Map e) => e.map((k, v) => MapEntry(k.toString(), v));

    final serviced = <int, DateTime>{};
    for (final e in l(json['serviced_pumps']).whereType<Map>()) {
      final id = ni(e['pump_id']);
      final on = apiDate(e['serviced_on']);
      if (id != null && on != null) serviced[id] = on;
    }

    return Job(
      id: s(json['id']),
      title: s(json['title']),
      status: s(json['status']),
      priority: s(json['priority']),
      category: s(json['category']),
      clientName: s(json['client_name']),
      technicianName: s(json['technician_name']),
      amount: n(json['amount']),
      raisedDate: json['raised_date']?.toString(),
      scheduledDate: json['scheduled_date']?.toString(),
      startDate: json['start_date']?.toString(),
      endDate: json['end_date']?.toString(),
      closedDate: json['closed_date']?.toString(),
      description: s(json['description']),
      clientId: ni(json['client_id']),
      technicianId: ni(json['technician_id']),
      amcTitle: ns(json['amc_title']),
      plantId: ni(json['plant_id']),
      plantName: ns(json['plant_name']),
      plantLocation: ns(json['plant_location']),
      contactPerson: ns(json['contact_person']),
      contactPhone: ns(json['contact_phone']),
      remarks: ns(json['remarks']),
      visitStatus: ns(json['visit_status']) ?? 'Planned',
      visitStatusSet: ns(json['visit_status_set']),
      amcVisitNo: ni(json['amc_visit_no']),
      originalVisitDate: ns(json['original_visit_date']),
      amcPumps: l(
        json['amc_pumps'],
      ).whereType<Map>().map((e) => JobAmcPump.fromJson(m(e))).toList(),
      servicedPumps: serviced,
      amcId: s(json['amc_id']).trim().isEmpty ? null : s(json['amc_id']).trim(),
      amcPlantName: s(json['amc_plant_name']).trim().isEmpty
          ? null
          : s(json['amc_plant_name']).trim(),
      technicians: l(json['technicians'])
          .whereType<Map>()
          .map(
            (e) => JobTechnician.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList(),
      images: l(json['images'])
          .whereType<Map>()
          .map(
            (e) =>
                JobImage.fromJson(e.map((k, v) => MapEntry(k.toString(), v))),
          )
          .toList(),
      reports: l(json['reports'])
          .whereType<Map>()
          .map(
            (e) =>
                JobReport.fromJson(e.map((k, v) => MapEntry(k.toString(), v))),
          )
          .toList(),
    );
  }
}

class JobTechnician {
  const JobTechnician({required this.id, required this.name, this.phone});

  final int id;
  final String name;
  final String? phone;

  static JobTechnician fromJson(Map<String, dynamic> json) {
    String s(Object? v) => v == null ? '' : v.toString();
    final phone = s(json['phone']).trim();
    return JobTechnician(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: s(json['name']),
      phone: phone.isEmpty ? null : phone,
    );
  }
}

/// A pump of the linked AMC, shown as a checklist when closing a visit.
class JobAmcPump {
  const JobAmcPump({
    required this.id,
    required this.serialNumber,
    required this.modelNumber,
  });

  final int id;
  final String serialNumber;
  final String modelNumber;

  String get label {
    final m = modelNumber.trim();
    return m.isEmpty ? serialNumber : '$serialNumber · $m';
  }

  static JobAmcPump fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return JobAmcPump(
      id: id is num ? id.toInt() : int.tryParse('$id') ?? 0,
      serialNumber: (json['serial_number'] ?? '').toString(),
      modelNumber: (json['model_number'] ?? '').toString(),
    );
  }
}

class JobImage {
  const JobImage({
    required this.id,
    required this.fileUrl,
    required this.fileName,
  });

  final int id;
  final String fileUrl;
  final String fileName;

  static JobImage fromJson(Map<String, dynamic> json) {
    String s(Object? v) => v == null ? '' : v.toString();
    return JobImage(
      id: (json['id'] as num?)?.toInt() ?? 0,
      fileUrl: s(json['file_url']),
      fileName: s(json['file_name']),
    );
  }
}

class JobReport {
  const JobReport({
    required this.id,
    required this.title,
    required this.status,
  });

  final String id;
  final String title;
  final String status;

  static JobReport fromJson(Map<String, dynamic> json) {
    String s(Object? v) => v == null ? '' : v.toString();
    return JobReport(
      id: s(json['id']),
      title: s(json['title']),
      status: s(json['status']),
    );
  }
}
