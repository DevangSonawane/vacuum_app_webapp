class Plant {
  const Plant({
    required this.id,
    required this.clientId,
    this.clientName,
    required this.plantName,
    this.location,
    this.region,
    this.contactPerson,
    this.contactPhone,
    this.contactEmail,
    this.amcCount = 0,
  });

  final int id;
  final int clientId;
  final String? clientName;
  final String plantName;
  final String? location;
  final String? region;
  final String? contactPerson;
  final String? contactPhone;
  final String? contactEmail;
  final int amcCount;

  static Plant fromJson(Map<String, dynamic> j) {
    String? s(Object? v) {
      final t = v?.toString().trim() ?? '';
      return t.isEmpty ? null : t;
    }

    int i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

    return Plant(
      id: i(j['id']),
      clientId: i(j['client_id']),
      clientName: s(j['client_name']),
      plantName: s(j['plant_name']) ?? '',
      location: s(j['location']),
      region: s(j['region']),
      contactPerson: s(j['contact_person']),
      contactPhone: s(j['contact_phone']),
      contactEmail: s(j['contact_email']),
      amcCount: i(j['amc_count']),
    );
  }

  /// "Kurkumbh 1 — Pune"
  String get label {
    final r = (region ?? '').trim();
    return r.isEmpty ? plantName : '$plantName — $r';
  }
}
