import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/api_date.dart';
import '../../../core/utils/error_message.dart';
import '../../../core/utils/initials.dart';
import '../../../core/utils/revenue.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/visit_status_badge.dart';
import '../application/dashboard_notifier.dart';
import '../domain/dashboard_data.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    return dashboard.when(
      loading: () => const _DashboardSkeleton(),
      error: (error, _) =>
          _DashboardError(message: friendlyErrorMessage(error)),
      data: (data) => data.technicianProfile != null
          ? _TechnicianDashboardBody(data: data)
          : _DashboardBody(data: data),
    );
  }
}

class _DashboardError extends ConsumerWidget {
  const _DashboardError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 12),
            AppButton(
              label: 'Retry',
              variant: AppButtonVariant.outline,
              onPressed: () => ref.read(dashboardProvider.notifier).refresh(),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 1024 ? 4 : 2;
    final stats = data.stats;

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardProvider.notifier).refresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Dashboard',
              subtitle: "Welcome back — here's what's happening today.",
            ),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: cols,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: width < 520 ? 1.55 : 1.9,
              children: [
                StatCard(
                  title: 'Active Jobs',
                  value: stats.activeJobs.toString(),
                  changePercent: stats.momActiveJobs,
                  icon: Icons.work_outline,
                  accentColor: AppColors.blue600,
                ),
                StatCard(
                  title: 'Total Clients',
                  value: stats.totalClients.toString(),
                  changePercent: stats.momClients,
                  icon: Icons.groups_outlined,
                  accentColor: AppColors.emerald500,
                ),
                StatCard(
                  title: 'Technicians',
                  value: stats.activeTechnicians.toString(),
                  subtitle: '${stats.totalTechnicians} total',
                  icon: Icons.engineering_outlined,
                  accentColor: AppColors.purple500,
                ),
                StatCard(
                  title: 'Revenue (Approved)',
                  value: fmtRevenue(stats.revenueApproved),
                  changePercent: stats.momRevenue,
                  icon: Icons.payments_outlined,
                  accentColor: AppColors.amber500,
                ),
              ],
            ),
            if (data.amcOverview != null) ...[
              const SizedBox(height: 16),
              _AmcOverviewCard(overview: data.amcOverview!),
            ],
            const SizedBox(height: 16),
            _JobsAndRevenueCard(items: data.monthlyStats),
            const SizedBox(height: 16),
            _JobStatusCard(items: data.jobStatusBreakdown),
            const SizedBox(height: 16),
            _RevenueTrendCard(items: data.revenueTrend),
            const SizedBox(height: 16),
            _QuickOverviewCard(items: data.quickOverview),
            const SizedBox(height: 16),
            _RecentJobsCard(
              items: data.recentJobs,
              onJobTap: (id) => context.go('/jobs/$id'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TechnicianDashboardBody extends StatelessWidget {
  const _TechnicianDashboardBody({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final stats = data.stats;
    final profile = data.technicianProfile;

    return RefreshIndicator(
      onRefresh: () async {},
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (profile != null) ...[
                  AppAvatar(
                    initials: initialsFromName(profile.name),
                    size: AppAvatarSize.lg,
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile != null ? 'Hi, ${profile.name}' : 'Dashboard',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (profile?.specialization.isNotEmpty == true)
                            Text(
                              profile!.specialization,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if ((profile?.rating ?? 0) > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  profile!.rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(onPressed: () {}, icon: const Icon(Icons.refresh)),
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: MediaQuery.sizeOf(context).width >= 1024 ? 3 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: MediaQuery.sizeOf(context).width < 520
                  ? 1.55
                  : 1.8,
              children: [
                StatCard(
                  title: 'Today\'s Visits',
                  value: stats.todayVisits.toString(),
                  icon: Icons.calendar_today_outlined,
                  accentColor: AppColors.blue600,
                ),
                StatCard(
                  title: 'This Week',
                  value: stats.weekVisits.toString(),
                  icon: Icons.schedule_outlined,
                  accentColor: AppColors.purple500,
                ),
                StatCard(
                  title: 'Open Jobs',
                  value: stats.openJobs.toString(),
                  icon: Icons.work_outline,
                  accentColor: AppColors.amber500,
                ),
                StatCard(
                  title: 'Closed Jobs',
                  value: stats.closedJobs.toString(),
                  icon: Icons.check_circle_outline,
                  accentColor: AppColors.emerald500,
                ),
                StatCard(
                  title: 'Pending Reports',
                  value: stats.pendingReports.toString(),
                  icon: Icons.description_outlined,
                  accentColor: AppColors.orange500,
                ),
                StatCard(
                  title: 'Revenue',
                  value: fmtRevenue(stats.totalRevenue),
                  icon: Icons.payments_outlined,
                  accentColor: AppColors.blue600,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _JobsAndRevenueCard(items: data.monthlyStats, technicianMode: true),
            const SizedBox(height: 16),
            _JobStatusCard(items: data.jobStatusBreakdown),
            const SizedBox(height: 16),
            _ScheduleCards(
              todayVisits: data.todayVisits,
              upcomingVisits: data.upcomingVisits,
              onJobTap: (id) => GoRouter.of(context).go('/jobs/$id'),
            ),
            const SizedBox(height: 16),
            _RecentJobsCard(
              items: data.recentJobs,
              onJobTap: (id) => GoRouter.of(context).go('/jobs/$id'),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobsAndRevenueCard extends StatelessWidget {
  const _JobsAndRevenueCard({required this.items, this.technicianMode = false});
  final List<MonthlyStat> items;
  final bool technicianMode;

  @override
  Widget build(BuildContext context) {
    final maxY = items.isEmpty
        ? 1.0
        : (items
                      .map(
                        (e) => technicianMode
                            ? (e.jobsAssigned > e.jobsCompleted
                                  ? e.jobsAssigned
                                  : e.jobsCompleted)
                            : (e.jobsRaised > e.jobsCompleted
                                  ? e.jobsRaised
                                  : e.jobsCompleted),
                      )
                      .reduce((a, b) => a > b ? a : b) +
                  2)
              .toDouble();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      technicianMode ? 'Monthly Performance' : 'Jobs & Revenue',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      technicianMode
                          ? 'Assigned vs Completed'
                          : 'Last 6 months',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.trending_up, color: AppColors.blue600, size: 18),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (v, meta) => Text(
                        v.toInt().toString(),
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= items.length) {
                          return const SizedBox.shrink();
                        }
                        final month = items[i].month.replaceAll(' 20', " '");
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            month,
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (int i = 0; i < items.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY:
                              (technicianMode
                                      ? items[i].jobsAssigned
                                      : items[i].jobsRaised)
                                  .toDouble(),
                          width: 10,
                          color: const Color(0xFFBFDBFE),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(4),
                            topRight: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: items[i].jobsCompleted.toDouble(),
                          width: 10,
                          color: AppColors.blue600,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(4),
                            topRight: Radius.circular(4),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleCards extends StatelessWidget {
  const _ScheduleCards({
    required this.todayVisits,
    required this.upcomingVisits,
    required this.onJobTap,
  });

  final List<DashboardVisit> todayVisits;
  final List<DashboardVisit> upcomingVisits;
  final ValueChanged<String> onJobTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _VisitListCard(
            title: "Today's Schedule",
            countLabel: '${todayVisits.length} visits',
            emptyLabel: 'No visits scheduled today',
            emptyIcon: Icons.calendar_today_outlined,
            visits: todayVisits,
            accent: AppColors.blue600,
            onJobTap: onJobTap,
            showDate: false,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _VisitListCard(
            title: 'Upcoming (14 days)',
            countLabel: '${upcomingVisits.length}',
            emptyLabel: 'No upcoming visits',
            emptyIcon: Icons.schedule_outlined,
            visits: upcomingVisits,
            accent: AppColors.purple500,
            onJobTap: onJobTap,
            showDate: true,
          ),
        ),
      ],
    );
  }
}

class _VisitListCard extends StatelessWidget {
  const _VisitListCard({
    required this.title,
    required this.countLabel,
    required this.emptyLabel,
    required this.emptyIcon,
    required this.visits,
    required this.accent,
    required this.onJobTap,
    required this.showDate,
  });

  final String title;
  final String countLabel;
  final String emptyLabel;
  final IconData emptyIcon;
  final List<DashboardVisit> visits;
  final Color accent;
  final ValueChanged<String> onJobTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                countLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (visits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(emptyIcon, size: 28, color: AppColors.gray400),
                    const SizedBox(height: 6),
                    Text(
                      emptyLabel,
                      style: TextStyle(color: Theme.of(context).hintColor),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              children: [
                for (final visit in visits)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onJobTap(visit.id),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF111827)
                              : AppColors.gray50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Theme.of(
                              context,
                            ).dividerColor.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                showDate
                                    ? Icons.calendar_month_outlined
                                    : Icons.work_outline,
                                size: 18,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    visit.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      if ((visit.clientName ?? '').isNotEmpty)
                                        Text(
                                          visit.clientName!,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Theme.of(context).hintColor,
                                          ),
                                        ),
                                      if ((visit.plantName ?? '').isNotEmpty)
                                        Text(
                                          visit.plantName!,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Theme.of(context).hintColor,
                                          ),
                                        ),
                                      if ((visit.siteLocation ?? '').isNotEmpty)
                                        Text(
                                          visit.siteLocation!,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Theme.of(context).hintColor,
                                          ),
                                        ),
                                      if ((visit.contactPerson ?? '')
                                          .isNotEmpty)
                                        Text(
                                          visit.contactPerson!,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Theme.of(context).hintColor,
                                          ),
                                        ),
                                      if ((visit.clientPhone ?? '').isNotEmpty)
                                        InkWell(
                                          onTap: () => launchUrl(
                                            Uri(
                                              scheme: 'tel',
                                              path: visit.clientPhone,
                                            ),
                                          ),
                                          child: Text(
                                            visit.clientPhone!,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.blue600,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                StatusBadge(label: visit.status),
                                if ((visit.visitStatus ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  VisitStatusBadge(
                                    status: visit.visitStatus!,
                                    compact: true,
                                  ),
                                ],
                                if (showDate &&
                                    apiDate(
                                          visit.scheduledDate ??
                                              visit.startDate,
                                        ) !=
                                        null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      fmtApiDate(
                                        visit.scheduledDate ?? visit.startDate,
                                      ),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Theme.of(context).hintColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _JobStatusCard extends StatelessWidget {
  const _JobStatusCard({required this.items});
  final List<JobStatusSlice> items;

  Color _colorFor(String status) {
    return switch (status) {
      'Raised' => AppColors.purple500,
      'Assigned' => AppColors.blue500,
      'In Progress' => AppColors.amber500,
      'Closed' => AppColors.emerald500,
      _ => AppColors.gray400,
    };
  }

  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (p, e) => p + e.count);
    final sections = items
        .where((e) => e.count > 0)
        .map(
          (e) => PieChartSectionData(
            value: e.count.toDouble(),
            color: _colorFor(e.status),
            radius: 40,
            showTitle: false,
          ),
        )
        .toList();

    final chart = SizedBox(
      width: 180,
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              centerSpaceRadius: 50,
              sectionsSpace: 2,
              sections: sections.isEmpty
                  ? [
                      PieChartSectionData(
                        value: 1,
                        color: Theme.of(
                          context,
                        ).dividerColor.withValues(alpha: 0.12),
                        radius: 40,
                        showTitle: false,
                      ),
                    ]
                  : sections,
            ),
          ),
          Text(
            total.toString(),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );

    final legend = Column(
      children: [
        for (final s in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _colorFor(s.status),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.status,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Text(
                  s.count.toString(),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
      ],
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Job Status', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 520;
              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: chart),
                    const SizedBox(height: 12),
                    legend,
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  chart,
                  const SizedBox(width: 16),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: legend,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RevenueTrendCard extends StatelessWidget {
  const _RevenueTrendCard({required this.items});
  final List<RevenueTrendPoint> items;

  @override
  Widget build(BuildContext context) {
    final points = <FlSpot>[
      for (int i = 0; i < items.length; i++)
        FlSpot(i.toDouble(), items[i].revenue.toDouble()),
    ];

    final maxY = items.isEmpty
        ? 1.0
        : (items.map((e) => e.revenue).reduce((a, b) => a > b ? a : b) * 1.15)
              .toDouble();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Revenue Trend', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY,
                gridData: FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, meta) => Text(
                        '₹${(v / 1000).toStringAsFixed(0)}k',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= items.length) {
                          return const SizedBox.shrink();
                        }
                        final month = items[i].month.replaceAll(' 20', " '");
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            month,
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: points,
                    isCurved: true,
                    color: AppColors.blue600,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickOverviewCard extends StatelessWidget {
  const _QuickOverviewCard({required this.items});
  final QuickOverview items;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Overview',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            label: 'Jobs This Month',
            item: items.jobsThisMonth,
            color: AppColors.blue600,
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            label: 'Jobs Completed',
            item: items.jobsCompleted,
            color: AppColors.emerald500,
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            label: 'Active Technicians',
            item: items.activeTechnicians,
            color: AppColors.purple500,
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            label: 'AMC Active',
            item: items.amcActive,
            color: AppColors.amber500,
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.label,
    required this.item,
    required this.color,
  });

  final String label;
  final QuickOverviewItem item;
  final Color color;

  int _pct(int v, int t) => t <= 0 ? 0 : ((v / t) * 100).round().clamp(0, 100);

  @override
  Widget build(BuildContext context) {
    final pct = _pct(item.value, item.target);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${item.value}/${item.target}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 8,
          decoration: BoxDecoration(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct / 100),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: t,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentJobsCard extends StatelessWidget {
  const _RecentJobsCard({required this.items, required this.onJobTap});

  final List<RecentJob> items;
  final ValueChanged<String> onJobTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent Activity',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No recent jobs',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              ),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).dividerColor.withValues(alpha: 0.12),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    showCheckboxColumn: false,
                    headingRowHeight: 42,
                    dataRowMinHeight: 48,
                    dataRowMaxHeight: 58,
                    dividerThickness: 0.8,
                    horizontalMargin: 16,
                    columnSpacing: 20,
                    headingRowColor: WidgetStatePropertyAll(
                      Theme.of(context).dividerColor.withValues(alpha: 0.12),
                    ),
                    columns: const [
                      DataColumn(label: Text('Job ID')),
                      DataColumn(label: Text('Title')),
                      DataColumn(label: Text('Client')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Priority')),
                      DataColumn(label: Text('Amount')),
                    ],
                    rows: [
                      for (final job in items)
                        DataRow(
                          onSelectChanged: (_) => onJobTap(job.id),
                          cells: [
                            DataCell(
                              Text(
                                job.id,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.blue600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            DataCell(
                              SizedBox(
                                width: 220,
                                child: Text(
                                  job.title,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Text(
                                job.clientName?.isNotEmpty == true
                                    ? job.clientName!
                                    : '—',
                              ),
                            ),
                            DataCell(StatusBadge(label: job.status)),
                            DataCell(StatusBadge(label: job.priority)),
                            DataCell(
                              Text(
                                fmtRevenue(job.amount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 1024 ? 4 : 2;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerBox(width: 220, height: 24, borderRadius: 10),
          const SizedBox(height: 6),
          const ShimmerBox(width: 320, height: 14, borderRadius: 8),
          const SizedBox(height: 16),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: width < 520 ? 1.6 : 1.9,
            children: const [
              AppCard(child: ShimmerBox(height: 92)),
              AppCard(child: ShimmerBox(height: 92)),
              AppCard(child: ShimmerBox(height: 92)),
              AppCard(child: ShimmerBox(height: 92)),
            ],
          ),
          const SizedBox(height: 16),
          const AppCard(child: ShimmerBox(height: 220)),
          const SizedBox(height: 16),
          const AppCard(child: ShimmerBox(height: 220)),
          const SizedBox(height: 16),
          const AppCard(child: ShimmerBox(height: 180)),
          const SizedBox(height: 16),
          const AppCard(child: ShimmerBox(height: 200)),
          const SizedBox(height: 16),
          const AppCard(child: ShimmerBox(height: 220)),
        ],
      ),
    );
  }
}

class _AmcOverviewCard extends StatelessWidget {
  const _AmcOverviewCard({required this.overview});

  final AmcOverview overview;

  @override
  Widget build(BuildContext context) {
    final o = overview;
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 1024 ? 5 : (width >= 600 ? 3 : 2);
    final hint = Theme.of(context).hintColor;

    Widget tile(String label, int value, Color color, {VoidCallback? onTap}) =>
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$value',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: hint),
                ),
              ],
            ),
          ),
        );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AMC & Service',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.calendar_month_outlined, size: 16),
                label: const Text('AMC Calendar'),
                onPressed: () => context.push('/amc/calendar'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: cols,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.9,
            children: [
              tile('AMC clients', o.totalAmcClients, AppColors.blue600),
              tile('AMC plants', o.totalAmcPlants, AppColors.purple500),
              tile('AMC pumps', o.totalAmcPumps, AppColors.blue500),
              tile(
                'Running contracts',
                o.runningContracts,
                AppColors.emerald500,
                onTap: () => context.go('/amc'),
              ),
              tile(
                'Upcoming AMC visits (30 days)',
                o.upcomingAmcVisits,
                AppColors.blue600,
              ),
              tile('Pending visits', o.pendingVisits, AppColors.red500),
              tile(
                'Completed this month',
                o.completedVisitsThisMonth,
                AppColors.emerald500,
              ),
              tile(
                'Completed this year',
                o.completedVisitsThisYear,
                AppColors.emerald500,
              ),
              tile('AMC expiring soon', o.amcExpiringSoon, AppColors.orange500),
              tile(
                'Pending service / breakdown',
                o.pendingServiceVisits,
                AppColors.amber500,
              ),
            ],
          ),
          if (o.expiringContracts.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Expiring contracts',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            for (final c in o.expiringContracts)
              InkWell(
                onTap: () => context.push('/amc/${c.id}/edit'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            c.clientName ?? c.title,
                            if ((c.plantName ?? '').isNotEmpty) c.plantName!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        c.daysLeft == null
                            ? fmtApiDate(c.endDate)
                            : '${c.daysLeft} days · ${fmtApiDate(c.endDate)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.orange500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (o.upcomingVisits.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Upcoming visits',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            for (final v in o.upcomingVisits)
              InkWell(
                onTap: () => context.push('/jobs/${v.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 80,
                        child: Text(
                          fmtApiDate(v.scheduledDate),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          [
                            if ((v.clientName ?? '').isNotEmpty) v.clientName!,
                            if ((v.plantName ?? '').isNotEmpty) v.plantName!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      if ((v.visitStatus ?? '').isNotEmpty)
                        VisitStatusBadge(status: v.visitStatus!, compact: true),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
