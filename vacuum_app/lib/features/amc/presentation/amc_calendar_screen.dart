import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/api_date.dart';
import '../../../core/utils/error_message.dart';
import '../../../core/utils/excel_download.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_dropdown_field.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/visit_status_badge.dart';
import '../../auth/application/auth_notifier.dart';
import '../../clients/data/clients_repository.dart';
import '../../clients/domain/client.dart';
import '../../plants/presentation/plant_picker.dart';
import '../application/amc_notifier.dart';
import '../domain/amc_calendar.dart';

/// Client-wise and plant-wise view of all AMC visits in a year.
class AmcCalendarScreen extends ConsumerStatefulWidget {
  const AmcCalendarScreen({super.key});

  @override
  ConsumerState<AmcCalendarScreen> createState() => _AmcCalendarScreenState();
}

class _AmcCalendarScreenState extends ConsumerState<AmcCalendarScreen> {
  bool _fy = true;
  late int _year = _currentFyStart();
  String _status = '';
  int? _clientId;
  int? _plantId;
  List<Client> _clients = const [];

  AsyncValue<AmcCalendar> _data = const AsyncLoading();
  bool _syncing = false;
  bool _exporting = false;

  static int _currentFyStart() {
    final n = DateTime.now();
    return n.month >= 4 ? n.year : n.year - 1;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_loadClients());
  }

  Future<void> _loadClients() async {
    try {
      final list = await ClientsRepository(
        dio: ref.read(dioProvider),
      ).fetchClients(limit: 500);
      if (mounted) setState(() => _clients = list);
    } catch (_) {
      // Filter stays empty; the calendar itself still loads.
    }
  }

  Future<void> _load() async {
    setState(() => _data = const AsyncLoading());
    try {
      final cal = await ref
          .read(amcRepositoryProvider)
          .fetchCalendar(
            year: _year,
            fy: _fy,
            clientId: _clientId,
            plantId: _plantId,
            status: _status,
          );
      if (mounted) setState(() => _data = AsyncData(cal));
    } catch (e, st) {
      if (mounted) setState(() => _data = AsyncError(e, st));
    }
  }

  void _change(VoidCallback fn) {
    setState(fn);
    unawaited(_load());
  }

  Future<void> _sync() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Sync calendar',
      body:
          'Create Visit Schedule entries for the upcoming calendar dates of every running AMC?',
      confirmLabel: 'Sync',
      confirmVariant: AppButtonVariant.primary,
    );
    if (!ok || !mounted) return;
    setState(() => _syncing = true);
    try {
      final r = await ref.read(amcRepositoryProvider).syncVisits();
      if (!mounted) return;
      final failed = r.failed.isEmpty ? '' : ' ${r.failed.length} failed.';
      AppToast.show(
        context,
        message:
            'Synced ${r.contracts ?? 0} contracts: ${r.describe()}.$failed',
        type: r.failed.isEmpty ? AppToastType.success : AppToastType.info,
        duration: const Duration(seconds: 6),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: friendlyErrorMessage(e),
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final label = _fy
          ? 'FY${(_year % 100).toString().padLeft(2, '0')}-${((_year + 1) % 100).toString().padLeft(2, '0')}'
          : '$_year';
      await downloadAndOpenExcel(
        ref.read(dioProvider),
        'amc/export/full',
        query: {
          'year': _year,
          'fy': _fy ? 1 : 0,
          'client_id': _clientId,
          'plant_id': _plantId,
          'status': _status,
        },
        fallbackFileName: 'AMC_Calendar_${label}_Full.xlsx',
      );
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Excel downloaded!',
        type: AppToastType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: friendlyErrorMessage(e, fallback: 'Export failed'),
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _openVisit(CalendarVisit v, AmcCalendarRow row) {
    if (v.id == null) {
      AppToast.show(
        context,
        message:
            'Visit ${v.amcVisitNo ?? ''} on ${fmtDmy(v.visitDate)} is not on the Visit Schedule yet. Open the AMC, or ask an admin to run Sync.',
        type: AppToastType.info,
        duration: const Duration(seconds: 5),
      );
      return;
    }
    context.push('/jobs/${v.id}').then((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = (ref.watch(authProvider).valueOrNull?.user?.role ?? '')
        .toLowerCase();
    final isAdmin = role == 'admin';
    final canExport = role == 'admin' || role == 'manager';
    String periodLabel(int y) => _fy
        ? 'FY ${(y % 100).toString().padLeft(2, '0')}-${((y + 1) % 100).toString().padLeft(2, '0')}'
        : '$y';

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/amc'),
                ),
                Expanded(
                  child: Text(
                    'AMC Calendar',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous year',
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => _change(() => _year--),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            periodLabel(_year),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next year',
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => _change(() => _year++),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Financial year')),
                      ButtonSegment(value: false, label: Text('Calendar year')),
                    ],
                    selected: {_fy},
                    onSelectionChanged: (v) => _change(() {
                      _fy = v.first;
                      if (!_fy) _year = DateTime.now().year;
                      if (_fy) _year = _currentFyStart();
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppDropdownField<int>(
                          label: 'Client',
                          value: _clientId,
                          allowNull: true,
                          nullLabel: 'All clients',
                          items: [
                            for (final c in _clients)
                              AppDropdownItem(value: c.id, label: c.name),
                          ],
                          onChanged: (v) => _change(() {
                            _clientId = v;
                            _plantId = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppDropdownField<String>(
                          label: 'Status',
                          value: _status,
                          items: const [
                            AppDropdownItem(value: '', label: 'All'),
                            AppDropdownItem(value: 'Active', label: 'Active'),
                            AppDropdownItem(
                              value: 'Expiring Soon',
                              label: 'Expiring Soon',
                            ),
                            AppDropdownItem(value: 'Expired', label: 'Expired'),
                          ],
                          onChanged: (v) => _change(() => _status = v ?? ''),
                        ),
                      ),
                    ],
                  ),
                  if (_clientId != null) ...[
                    const SizedBox(height: 12),
                    PlantPicker(
                      label: 'Plant',
                      clientId: _clientId,
                      value: _plantId,
                      allowNone: true,
                      onChanged: (p) => _change(() => _plantId = p?.id),
                    ),
                  ],
                  if (isAdmin || canExport) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (isAdmin)
                          AppButton(
                            label: 'Sync calendar',
                            size: AppButtonSize.sm,
                            variant: AppButtonVariant.secondary,
                            loading: _syncing,
                            leading: const Icon(Icons.sync),
                            onPressed: _syncing ? null : _sync,
                          ),
                        if (canExport)
                          AppButton(
                            label: 'Download workbook',
                            size: AppButtonSize.sm,
                            variant: AppButtonVariant.secondary,
                            loading: _exporting,
                            leading: const Icon(Icons.download_outlined),
                            onPressed: _exporting ? null : _export,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            ..._data.when(
              loading: () => const [
                AppCard(child: ShimmerBox(height: 60)),
                SizedBox(height: 12),
                AppCard(child: ShimmerBox(height: 160)),
              ],
              error: (e, _) => [
                EmptyState(
                  icon: Icons.error_outline,
                  title: 'Failed to load calendar',
                  description: friendlyErrorMessage(e),
                ),
              ],
              data: (cal) => [
                _Summary(summary: cal.summary),
                const SizedBox(height: 12),
                if (cal.rows.isEmpty)
                  const EmptyState(
                    icon: Icons.calendar_month_outlined,
                    title: 'No AMC visits',
                    description: 'No contracts match these filters.',
                  )
                else
                  for (final row in cal.rows) ...[
                    _CalendarRowCard(
                      row: row,
                      months: cal.period.months,
                      onVisit: (v) => _openVisit(v, row),
                      onEdit: canExport
                          ? () => context.push('/amc/${row.id}/edit').then((_) {
                              if (mounted) unawaited(_load());
                            })
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.summary});

  final CalendarSummary summary;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, int value) => Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        Text(
          label,
          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 11),
        ),
      ],
    );

    return AppCard(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              stat('Contracts', summary.contracts),
              stat('Clients', summary.clients),
              stat('Plants', summary.plants),
              stat('Pumps', summary.pumps),
              stat('Visits', summary.visits),
            ],
          ),
          if (summary.byStatus.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (final e in summary.byStatus.entries)
                  _CountChip(status: e.key, count: e.value),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.status, required this.count});

  final String status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = VisitStatusBadge.colorsFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.$1,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$status: $count',
        style: TextStyle(
          color: c.$2,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

const _registerColors = <String, (Color, Color)>{
  'Expired': (Color(0xFFFEE2E2), Color(0xFF991B1B)),
  'About To Expire': (Color(0xFFFFEDD5), Color(0xFF9A3412)),
  'On Time': (Color(0xFFD1FAE5), Color(0xFF065F46)),
};

class _CalendarRowCard extends StatefulWidget {
  const _CalendarRowCard({
    required this.row,
    required this.months,
    required this.onVisit,
    this.onEdit,
  });

  final AmcCalendarRow row;
  final List<CalendarMonth> months;
  final ValueChanged<CalendarVisit> onVisit;
  final VoidCallback? onEdit;

  @override
  State<_CalendarRowCard> createState() => _CalendarRowCardState();
}

class _CalendarRowCardState extends State<_CalendarRowCard> {
  bool _showPumps = false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final hint = Theme.of(context).hintColor;
    final reg = _registerColors[row.registerStatus];
    final plant = [
      if ((row.plantName ?? '').isNotEmpty) row.plantName!,
      if ((row.region ?? '').isNotEmpty) row.region!,
    ].join(' · ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.clientName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    if (plant.isNotEmpty)
                      Text(
                        plant,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.purple500,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      '${row.id} · ${row.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: hint, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (reg != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: reg.$1,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        row.registerStatus,
                        style: TextStyle(
                          color: reg.$2,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    StatusBadge(label: row.status),
                  if (widget.onEdit != null)
                    IconButton(
                      tooltip: 'Open AMC',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: widget.onEdit,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (row.nature != null)
                _Info(icon: Icons.repeat, text: row.nature!),
              _Info(
                icon: Icons.date_range_outlined,
                text: '${fmtDmy(row.startDate)} – ${fmtDmy(row.endDate)}',
              ),
              if (row.daysLeft != null)
                _Info(
                  icon: Icons.hourglass_bottom,
                  text: '${row.daysLeft} days left',
                ),
              if (row.nextPlanned != null)
                _Info(
                  icon: Icons.event_outlined,
                  text: 'Next: ${fmtDmy(row.nextPlanned)}',
                ),
              if ((row.contactPerson ?? '').isNotEmpty)
                _Info(icon: Icons.person_outline, text: row.contactPerson!),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final m in widget.months)
                  _MonthCell(
                    month: m,
                    visits: row.visitsIn(m.y, m.m),
                    onVisit: widget.onVisit,
                  ),
              ],
            ),
          ),
          if (row.pumps.isNotEmpty) ...[
            const SizedBox(height: 4),
            InkWell(
              onTap: () => setState(() => _showPumps = !_showPumps),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Text(
                      'Pumps (${row.pumps.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    Icon(
                      _showPumps ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
            if (_showPumps)
              for (final p in row.pumps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                p.serialNumber,
                                if (p.modelNumber.isNotEmpty) p.modelNumber,
                              ].join(' · '),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              p.serviceDates.isEmpty
                                  ? 'Not serviced yet'
                                  : 'Serviced: ${p.serviceDates.map(fmtDmy).join(', ')}',
                              style: TextStyle(color: hint, fontSize: 11),
                            ),
                            if (p.breakdownDates.isNotEmpty)
                              Text(
                                'Breakdown: ${p.breakdownDates.map(fmtDmy).join(', ')}',
                                style: const TextStyle(
                                  color: AppColors.red500,
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        'Next ${fmtDmy(p.nextService)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: hint),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 11, color: hint)),
      ],
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.month,
    required this.visits,
    required this.onVisit,
  });

  final CalendarMonth month;
  final List<CalendarVisit> visits;
  final ValueChanged<CalendarVisit> onVisit;

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).dividerColor.withValues(alpha: 0.15);
    return Container(
      width: 64,
      constraints: const BoxConstraints(minHeight: 64),
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            month.label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(height: 4),
          for (final v in visits)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: _VisitChip(visit: v, onTap: () => onVisit(v)),
            ),
        ],
      ),
    );
  }
}

class _VisitChip extends StatelessWidget {
  const _VisitChip({required this.visit, required this.onTap});

  final CalendarVisit visit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = VisitStatusBadge.colorsFor(visit.visitStatus);
    final day = visit.visitDate?.day.toString().padLeft(2, '0') ?? '--';
    final tip = [
      'Visit ${visit.amcVisitNo ?? ''} · ${fmtDmy(visit.visitDate)}',
      visit.visitStatus,
      if ((visit.technicianNames ?? '').isNotEmpty) visit.technicianNames!,
      if (visit.unsynced) 'Not on Visit Schedule yet',
    ].join('\n');
    return Tooltip(
      message: tip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(
            color: c.$1,
            borderRadius: BorderRadius.circular(6),
            border: visit.unsynced
                ? Border.all(color: c.$2, style: BorderStyle.solid, width: 1)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day${visit.amcVisitNo != null ? ' #${visit.amcVisitNo}' : ''}',
                style: TextStyle(
                  color: c.$2,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (visit.hasReport) ...[
                const SizedBox(width: 2),
                Icon(Icons.description_outlined, size: 10, color: c.$2),
              ],
              if (visit.unsynced) ...[
                const SizedBox(width: 2),
                Icon(Icons.cloud_off_outlined, size: 10, color: c.$2),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
