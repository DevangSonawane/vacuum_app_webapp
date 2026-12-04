class DashboardData {
  const DashboardData({
    required this.stats,
    required this.jobStatusBreakdown,
    required this.monthlyStats,
    required this.revenueTrend,
    required this.quickOverview,
    required this.recentJobs,
    required this.todayVisits,
    required this.upcomingVisits,
    required this.technicianProfile,
    this.amcOverview,
  });

  final DashboardStats stats;
  final List<JobStatusSlice> jobStatusBreakdown;
  final List<MonthlyStat> monthlyStats;
  final List<RevenueTrendPoint> revenueTrend;
  final QuickOverview quickOverview;
  final List<RecentJob> recentJobs;
  final List<DashboardVisit> todayVisits;
  final List<DashboardVisit> upcomingVisits;
  final TechnicianDashboardProfile? technicianProfile;

  /// Admin / manager dashboard only.
  final AmcOverview? amcOverview;

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    return DashboardData(
      stats: DashboardStats.fromJson(_asMap(json['stats'])),
      jobStatusBreakdown: _asList(
        json['job_status_breakdown'],
      ).map((e) => JobStatusSlice.fromJson(_asMap(e))).toList(),
      monthlyStats: _asList(
        json['monthly_stats'],
      ).map((e) => MonthlyStat.fromJson(_asMap(e))).toList(),
      revenueTrend: _asList(
        json['revenue_trend'],
      ).map((e) => RevenueTrendPoint.fromJson(_asMap(e))).toList(),
      quickOverview: QuickOverview.fromJson(_asMap(json['quick_overview'])),
      recentJobs: _asList(
        json['recent_jobs'],
      ).map((e) => RecentJob.fromJson(_asMap(e))).toList(),
      todayVisits: _asList(
        json['today_visits'],
      ).map((e) => DashboardVisit.fromJson(_asMap(e))).toList(),
      upcomingVisits: _asList(
        json['upcoming_visits'],
      ).map((e) => DashboardVisit.fromJson(_asMap(e))).toList(),
      technicianProfile: json['technician_profile'] == null
          ? null
          : TechnicianDashboardProfile.fromJson(
              _asMap(json['technician_profile']),
            ),
      amcOverview: json['amc_overview'] is Map
          ? AmcOverview.fromJson(_asMap(json['amc_overview']))
          : null,
    );
  }
}

class TechnicianDashboardProfile {
  const TechnicianDashboardProfile({
    required this.name,
    required this.avatar,
    required this.specialization,
    required this.rating,
  });

  final String name;
  final String avatar;
  final String specialization;
  final num rating;

  factory TechnicianDashboardProfile.fromJson(Map<String, dynamic> json) {
    return TechnicianDashboardProfile(
      name: (json['name'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      specialization: (json['specialization'] ?? '').toString(),
      rating: _asNum(json['rating']),
    );
  }
}

class DashboardStats {
  const DashboardStats({
    required this.activeJobs,
    required this.totalClients,
    required this.activeTechnicians,
    required this.totalTechnicians,
    required this.revenueApproved,
    required this.momActiveJobs,
    required this.momClients,
    required this.momRevenue,
    required this.todayVisits,
    required this.weekVisits,
    required this.openJobs,
    required this.closedJobs,
    required this.pendingReports,
    required this.totalRevenue,
  });

  final int activeJobs;
  final int totalClients;
  final int activeTechnicians;
  final int totalTechnicians;
  final num revenueApproved;
  final num momActiveJobs;
  final num momClients;
  final num momRevenue;
  final int todayVisits;
  final int weekVisits;
  final int openJobs;
  final int closedJobs;
  final int pendingReports;
  final num totalRevenue;

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      activeJobs: _asInt(json['active_jobs']),
      totalClients: _asInt(json['total_clients']),
      activeTechnicians: _asInt(json['active_technicians']),
      totalTechnicians: _asInt(json['total_technicians']),
      revenueApproved: _asNum(json['revenue_approved']),
      momActiveJobs: _asNum(json['mom_active_jobs']),
      momClients: _asNum(json['mom_clients']),
      momRevenue: _asNum(json['mom_revenue']),
      todayVisits: _asInt(json['today_visits']),
      weekVisits: _asInt(json['week_visits']),
      openJobs: _asInt(json['open_jobs']),
      closedJobs: _asInt(json['closed_jobs']),
      pendingReports: _asInt(json['pending_reports']),
      totalRevenue: _asNum(json['total_revenue']),
    );
  }
}

class JobStatusSlice {
  const JobStatusSlice({required this.status, required this.count});
  final String status;
  final int count;

  factory JobStatusSlice.fromJson(Map<String, dynamic> json) {
    return JobStatusSlice(
      status: (json['status'] ?? '').toString(),
      count: _asInt(json['count']),
    );
  }
}

class MonthlyStat {
  const MonthlyStat({
    required this.month,
    required this.jobsAssigned,
    required this.jobsRaised,
    required this.jobsCompleted,
    required this.revenue,
  });

  final String month;
  final int jobsAssigned;
  final int jobsRaised;
  final int jobsCompleted;
  final num revenue;

  factory MonthlyStat.fromJson(Map<String, dynamic> json) {
    return MonthlyStat(
      month: (json['month'] ?? '').toString(),
      jobsAssigned: _asInt(json['jobs_assigned']),
      jobsRaised: _asInt(json['jobs_raised']),
      jobsCompleted: _asInt(json['jobs_completed']),
      revenue: _asNum(json['revenue']),
    );
  }
}

class RevenueTrendPoint {
  const RevenueTrendPoint({required this.month, required this.revenue});
  final String month;
  final num revenue;

  factory RevenueTrendPoint.fromJson(Map<String, dynamic> json) {
    return RevenueTrendPoint(
      month: (json['month'] ?? '').toString(),
      revenue: _asNum(json['revenue']),
    );
  }
}

class QuickOverview {
  const QuickOverview({
    required this.jobsThisMonth,
    required this.jobsCompleted,
    required this.activeTechnicians,
    required this.amcActive,
  });

  final QuickOverviewItem jobsThisMonth;
  final QuickOverviewItem jobsCompleted;
  final QuickOverviewItem activeTechnicians;
  final QuickOverviewItem amcActive;

  factory QuickOverview.fromJson(Map<String, dynamic> json) {
    return QuickOverview(
      jobsThisMonth: QuickOverviewItem.fromJson(
        _asMap(json['jobs_this_month']),
      ),
      jobsCompleted: QuickOverviewItem.fromJson(_asMap(json['jobs_completed'])),
      activeTechnicians: QuickOverviewItem.fromJson(
        _asMap(json['active_technicians']),
      ),
      amcActive: QuickOverviewItem.fromJson(_asMap(json['amc_active'])),
    );
  }
}

class QuickOverviewItem {
  const QuickOverviewItem({required this.value, required this.target});
  final int value;
  final int target;

  factory QuickOverviewItem.fromJson(Map<String, dynamic> json) {
    return QuickOverviewItem(
      value: _asInt(json['value']),
      target: _asInt(json['target']),
    );
  }
}

class RecentJob {
  const RecentJob({
    required this.id,
    required this.title,
    required this.status,
    required this.priority,
    required this.amount,
    required this.clientName,
  });

  final String id;
  final String title;
  final String status;
  final String priority;
  final num amount;
  final String? clientName;

  factory RecentJob.fromJson(Map<String, dynamic> json) {
    return RecentJob(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      priority: (json['priority'] ?? '').toString(),
      amount: _asNum(json['amount']),
      clientName: (json['client_name'] as Object?)?.toString(),
    );
  }
}

class DashboardVisit {
  const DashboardVisit({
    required this.id,
    required this.title,
    required this.status,
    required this.clientName,
    required this.siteLocation,
    required this.clientPhone,
    required this.scheduledDate,
    this.startDate,
    this.contactPerson,
    this.visitStatus,
    this.plantName,
  });

  final String id;
  final String title;
  final String status;
  final String? clientName;
  final String? siteLocation;
  final String? clientPhone;
  final String? scheduledDate;
  final String? startDate;
  final String? contactPerson;
  final String? visitStatus;
  final String? plantName;

  factory DashboardVisit.fromJson(Map<String, dynamic> json) {
    return DashboardVisit(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      clientName: (json['client_name'] as Object?)?.toString(),
      siteLocation: (json['site_location'] as Object?)?.toString(),
      clientPhone: (json['client_phone'] as Object?)?.toString(),
      scheduledDate: (json['scheduled_date'] ?? json['visit_date'] as Object?)
          ?.toString(),
      startDate: (json['start_date'] as Object?)?.toString(),
      contactPerson: (json['contact_person'] as Object?)?.toString(),
      visitStatus: (json['visit_status'] as Object?)?.toString(),
      plantName: (json['plant_name'] as Object?)?.toString(),
    );
  }
}

/// `data.amc_overview` on GET /dashboard: the AMC & Service tiles.
class AmcOverview {
  const AmcOverview({
    required this.totalAmcClients,
    required this.totalAmcPlants,
    required this.totalAmcPumps,
    required this.runningContracts,
    required this.upcomingAmcVisits,
    required this.pendingVisits,
    required this.completedVisitsThisYear,
    required this.completedVisitsThisMonth,
    required this.amcExpiringSoon,
    required this.pendingServiceVisits,
    required this.expiringContracts,
    required this.upcomingVisits,
  });

  final int totalAmcClients;
  final int totalAmcPlants;
  final int totalAmcPumps;
  final int runningContracts;
  final int upcomingAmcVisits; // next 30 days
  final int pendingVisits;
  final int completedVisitsThisYear;
  final int completedVisitsThisMonth;
  final int amcExpiringSoon;
  final int pendingServiceVisits; // pending Service + Breakdown
  final List<ExpiringContract> expiringContracts;
  final List<DashboardVisit> upcomingVisits;

  factory AmcOverview.fromJson(Map<String, dynamic> j) {
    return AmcOverview(
      totalAmcClients: _asInt(j['total_amc_clients']),
      totalAmcPlants: _asInt(j['total_amc_plants']),
      totalAmcPumps: _asInt(j['total_amc_pumps']),
      runningContracts: _asInt(j['running_contracts']),
      upcomingAmcVisits: _asInt(j['upcoming_amc_visits']),
      pendingVisits: _asInt(j['pending_visits']),
      completedVisitsThisYear: _asInt(j['completed_visits_this_year']),
      completedVisitsThisMonth: _asInt(j['completed_visits_this_month']),
      amcExpiringSoon: _asInt(j['amc_expiring_soon']),
      pendingServiceVisits: _asInt(j['pending_service_visits']),
      expiringContracts: _asList(
        j['expiring_contracts'],
      ).map((e) => ExpiringContract.fromJson(_asMap(e))).toList(),
      upcomingVisits: _asList(
        j['upcoming_visits'],
      ).map((e) => DashboardVisit.fromJson(_asMap(e))).toList(),
    );
  }
}

class ExpiringContract {
  const ExpiringContract({
    required this.id,
    required this.title,
    this.endDate,
    this.daysLeft,
    this.clientName,
    this.plantName,
  });

  final String id;
  final String title;
  final String? endDate;
  final int? daysLeft;
  final String? clientName;
  final String? plantName;

  factory ExpiringContract.fromJson(Map<String, dynamic> j) {
    return ExpiringContract(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      endDate: (j['end_date'] as Object?)?.toString(),
      daysLeft: j['days_left'] == null ? null : _asInt(j['days_left']),
      clientName: (j['client_name'] as Object?)?.toString(),
      plantName: (j['plant_name'] as Object?)?.toString(),
    );
  }
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString()) ?? 0;
}

num _asNum(Object? value) {
  if (value is num) return value;
  return num.tryParse((value ?? '').toString()) ?? 0;
}

List<dynamic> _asList(Object? value) => value is List ? value : const [];

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((k, v) => MapEntry(k.toString(), v));
  return <String, dynamic>{};
}
