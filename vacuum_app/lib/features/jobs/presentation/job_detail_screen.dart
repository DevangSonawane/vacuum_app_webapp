import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/api_date.dart';
import '../../../core/utils/error_message.dart';
import '../../../shared/widgets/bottom_safe_area.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/visit_status_badge.dart';
import '../../auth/application/auth_notifier.dart';
import '../application/jobs_notifier.dart';
import '../domain/job.dart';
import 'close_job_sheet.dart';
import 'edit_visit_sheet.dart';

const _pipeline = ['Raised', 'Assigned', 'In Progress', 'Closed'];

class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  AsyncValue<Job?> _job = const AsyncLoading();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _job = const AsyncLoading());
    final notifier = ref.read(jobsProvider.notifier);
    final j = await notifier.fetchDetail(widget.id);
    if (!mounted) return;
    setState(() {
      _job = j == null && notifier.lastError != null
          ? AsyncError(notifier.lastError!, StackTrace.current)
          : AsyncData(j);
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).valueOrNull?.user?.role ?? '';
    final canRaise = role.toLowerCase() != 'labour';
    final isOffice = const {
      'admin',
      'manager',
      'engineer',
    }.contains(role.toLowerCase());

    return Scaffold(
      body: _job.when(
        loading: () => const _JobDetailSkeleton(),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline,
          title: 'Failed to load',
          description: e is String ? e : friendlyErrorMessage(e),
        ),
        data: (job) {
          if (job == null) {
            return const EmptyState(
              icon: Icons.work_outline,
              title: 'Not found',
              description: 'Job not available.',
            );
          }
          final next = _nextStatus(job.status);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        final nav = Navigator.of(context);
                        if (nav.canPop()) {
                          nav.pop();
                        } else {
                          context.go('/jobs');
                        }
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).dividerColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.arrow_back),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.id,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w900,
                              color: AppColors.blue600,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            job.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _HeaderCard(job: job),
                const SizedBox(height: 16),
                _InfoGrid(job: job),
                const SizedBox(height: 16),
                if (isOffice &&
                    job.status != 'Closed' &&
                    job.status != 'Cancelled') ...[
                  AppButton(
                    label: 'Edit / Reschedule Visit',
                    variant: AppButtonVariant.secondary,
                    expanded: true,
                    leading: const Icon(Icons.edit_calendar_outlined),
                    onPressed: () async {
                      final saved = await showEditVisitSheet(context, job);
                      if (saved) await _load();
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                if ((job.remarks ?? '').isNotEmpty) ...[
                  Text(
                    'Remarks',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  AppCard(child: Text(job.remarks!)),
                  const SizedBox(height: 16),
                ],
                if (job.amcPumps.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pumps serviced (${job.servicedPumps.length}/${job.amcPumps.length})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (isOffice && job.status == 'Closed')
                        TextButton(
                          onPressed: () async {
                            final saved = await showCorrectPumpsSheet(
                              context,
                              job,
                            );
                            if (saved) await _load();
                          },
                          child: const Text('Correct'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        for (final p in job.amcPumps)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Icon(
                                  job.servicedPumps.containsKey(p.id)
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  size: 18,
                                  color: job.servicedPumps.containsKey(p.id)
                                      ? AppColors.emerald500
                                      : AppColors.gray400,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    p.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  job.servicedPumps.containsKey(p.id)
                                      ? fmtDmy(job.servicedPumps[p.id])
                                      : (job.status == 'Closed'
                                            ? 'Not serviced'
                                            : '—'),
                                  style: TextStyle(
                                    color: Theme.of(context).hintColor,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (job.description.isNotEmpty) ...[
                  Text(
                    'Description',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  AppCard(child: Text(job.description)),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Pipeline',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _Stepper(current: job.status),
                const SizedBox(height: 16),
                Text(
                  'Verification Photos (${job.images.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (job.images.isEmpty)
                  Text(
                    'No photos',
                    style: TextStyle(color: Theme.of(context).hintColor),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: MediaQuery.sizeOf(context).width >= 600
                          ? 3
                          : 2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: job.images.length,
                    itemBuilder: (context, i) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: CachedNetworkImage(
                        imageUrl: job.images[i].fileUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            const ShimmerBox(height: 80),
                        errorWidget: (context, url, error) =>
                            const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  'Reports (${job.reports.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (job.reports.isEmpty)
                  Text(
                    'No reports',
                    style: TextStyle(color: Theme.of(context).hintColor),
                  )
                else
                  Column(
                    children: [
                      for (final r in job.reports)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            onTap: () => context.go('/reports/${r.id}'),
                            child: Row(
                              children: [
                                Text(
                                  r.id,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.blue600,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    r.title,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                                StatusBadge(label: r.status),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 20),
                if (job.status == 'Closed')
                  AppCard(
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD1FAE5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.check_circle,
                            color: AppColors.emerald500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'This job is closed',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                job.closedDate != null
                                    ? 'Closed on ${_shortDate(job.closedDate)}'
                                    : 'No closed date recorded',
                                style: TextStyle(
                                  color: Theme.of(context).hintColor,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else if (job.status == 'Cancelled')
                  AppCard(
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.cancel_outlined,
                            color: AppColors.red500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'This visit is cancelled',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                'A WhatsApp notification should be sent to the client and concerned team members.',
                                style: TextStyle(
                                  color: Theme.of(context).hintColor,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else if (canRaise && next != null)
                  BottomSafeArea(
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Actions',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 10),
                          AppButton(
                            label: job.status == 'In Progress'
                                ? 'Close Job with Verification'
                                : 'Advance to $next',
                            expanded: true,
                            onPressed: () async {
                              if (job.status == 'In Progress') {
                                await _openCloseSheet(context, ref, job: job);
                                return;
                              }
                              final notifier = ref.read(jobsProvider.notifier);
                              final ok = await notifier.advanceStatus(
                                job.id,
                                next,
                              );
                              if (!context.mounted) return;
                              if (!ok) {
                                AppToast.show(
                                  context,
                                  message:
                                      notifier.lastError ?? 'Failed to advance',
                                  type: AppToastType.error,
                                );
                                return;
                              }
                              await _load();
                              if (!context.mounted) return;
                              AppToast.show(
                                context,
                                message: 'Moved to $next',
                                type: AppToastType.success,
                              );
                            },
                          ),
                          if ((role.toLowerCase() == 'admin' ||
                                  role.toLowerCase() == 'manager') &&
                              (job.status == 'Raised' ||
                                  job.status == 'Assigned')) ...[
                            const SizedBox(height: 10),
                            AppButton(
                              label: 'Cancel Visit',
                              variant: AppButtonVariant.danger,
                              expanded: true,
                              onPressed: () async {
                                await _confirmCancelJob(context, ref, job: job);
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  String? _nextStatus(String current) => switch (current) {
    'Raised' => 'Assigned',
    'Assigned' => 'In Progress',
    'In Progress' => 'Closed',
    _ => null,
  };

  Future<void> _openCloseSheet(
    BuildContext context,
    WidgetRef ref, {
    required Job job,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => CloseJobSheet(
        jobId: job.id,
        title: job.title,
        pumps: job.amcPumps,
        onClose: (files, pumpIds) async {
          final confirmed = await showConfirmDialog(
            context,
            title: 'Close Job',
            body: 'Close this job now? You can close without photos if needed.',
            confirmLabel: 'Close',
            confirmVariant: AppButtonVariant.primary,
          );
          if (!confirmed || !context.mounted) return;

          final notifier = ref.read(jobsProvider.notifier);
          final okUploads = await notifier.uploadAndLinkImages(job.id, files);
          final uploadError = okUploads ? null : notifier.lastError;
          final okStatus = await notifier.closeJob(job.id, pumpIds: pumpIds);

          if (!context.mounted) return;
          Navigator.of(ctx).pop();
          AppToast.show(
            context,
            message: (okUploads && okStatus)
                ? 'Job closed'
                : (!okStatus
                      ? (notifier.lastError ?? 'Failed to close job')
                      : 'Job closed, but photos failed to upload: ${uploadError ?? ''}'),
            type: (okUploads && okStatus)
                ? AppToastType.success
                : AppToastType.error,
          );
          if (okStatus) {
            await _load();
          }
        },
      ),
    );
  }

  Future<void> _confirmCancelJob(
    BuildContext context,
    WidgetRef ref, {
    required Job job,
  }) async {
    if (job.status == 'Closed' || job.status == 'Cancelled') return;
    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => const _CancelVisitDialog(
        title: 'Cancel Visit',
        body:
            'This visit will be marked as cancelled and the client should receive a WhatsApp notification.',
        hintText: 'e.g. Client asked to reschedule',
        cancelLabel: 'Keep Visit',
        confirmLabel: 'Cancel Visit',
      ),
    );
    if (reason == null || !context.mounted) return;

    final ok = await ref
        .read(jobsProvider.notifier)
        .cancelJob(job.id, reason: reason);
    if (!context.mounted) return;
    if (!ok) {
      AppToast.show(
        context,
        message: 'Failed to cancel visit',
        type: AppToastType.error,
      );
      return;
    }
    await _load();
    if (!context.mounted) return;
    AppToast.show(
      context,
      message: 'Visit cancelled',
      type: AppToastType.success,
    );
  }
}

class _CancelVisitDialog extends StatefulWidget {
  const _CancelVisitDialog({
    required this.title,
    required this.body,
    required this.hintText,
    required this.cancelLabel,
    required this.confirmLabel,
  });

  final String title;
  final String body;
  final String hintText;
  final String cancelLabel;
  final String confirmLabel;

  @override
  State<_CancelVisitDialog> createState() => _CancelVisitDialogState();
}

class _CancelVisitDialogState extends State<_CancelVisitDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.body),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Cancel reason',
                hintText: widget.hintText,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(widget.cancelLabel),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF2563EB), Color(0xFF0F172A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.work_outline, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.id,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        job.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        job.clientDisplayName.isNotEmpty
                            ? job.clientDisplayName
                            : '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.84),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${job.amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Amount',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.76),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusBadge(label: job.status),
                VisitStatusBadge(status: job.visitStatus),
                _HeroChip(label: job.priority),
                if (job.category.isNotEmpty) _HeroChip(label: job.category),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 600 ? 2 : 1;

    final phone = (job.contactPhone ?? '').trim();
    final items =
        <({String label, String value, IconData icon, VoidCallback? onTap})>[
          (
            label: 'Client',
            value: job.clientName.isNotEmpty ? job.clientName : '—',
            icon: Icons.groups_outlined,
            onTap: null,
          ),
          if (job.displayPlantName.isNotEmpty)
            (
              label: 'Plant',
              value: job.displayPlantName,
              icon: Icons.factory_outlined,
              onTap: null,
            ),
          (
            label: 'Plant Location',
            value: (job.plantLocation ?? '').isNotEmpty
                ? job.plantLocation!
                : '—',
            icon: Icons.location_on_outlined,
            onTap: null,
          ),
          (
            label: 'Client User Name',
            value: (job.contactPerson ?? '').isNotEmpty
                ? job.contactPerson!
                : '—',
            icon: Icons.person_outline,
            onTap: null,
          ),
          (
            label: phone.isEmpty ? 'Contact No.' : 'Contact No. (tap to call)',
            value: phone.isEmpty ? '—' : phone,
            icon: Icons.phone_outlined,
            onTap: phone.isEmpty
                ? null
                : () => launchUrl(Uri(scheme: 'tel', path: phone)),
          ),
          (
            label: 'Visit Type',
            value: job.category.isEmpty ? '—' : job.category,
            icon: Icons.category_outlined,
            onTap: null,
          ),
          if ((job.amcId ?? '').isNotEmpty)
            (
              label: 'AMC',
              value: job.amcVisitNo != null
                  ? '${job.amcId} · Visit ${job.amcVisitNo}'
                  : job.amcId!,
              icon: Icons.verified_user_outlined,
              onTap: null,
            ),
          (
            label: 'Technician',
            value: job.technicianDisplayName.isNotEmpty
                ? job.technicianDisplayName
                : '—',
            icon: Icons.engineering_outlined,
            onTap: null,
          ),
          (
            label: 'Amount',
            value: '₹${job.amount.toStringAsFixed(0)}',
            icon: Icons.currency_rupee,
            onTap: null,
          ),
          (
            label: 'Raised',
            value: _shortDate(job.raisedDate),
            icon: Icons.calendar_today_outlined,
            onTap: null,
          ),
          (
            label:
                job.scheduledDate == null &&
                    (job.startDate != null || job.endDate != null)
                ? 'Visit Window'
                : 'Visit Date',
            value: _jobScheduleText(job),
            icon: Icons.event_outlined,
            onTap: null,
          ),
          if (job.originalVisitDay != null &&
              job.originalVisitDay != job.visitDay)
            (
              label: 'Originally Planned',
              value: fmtDmy(job.originalVisitDay),
              icon: Icons.history,
              onTap: null,
            ),
          (
            label: 'Closed',
            value: _shortDate(job.closedDate),
            icon: Icons.check_circle_outline,
            onTap: null,
          ),
        ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: cols == 1 ? 5.0 : 4.4,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => InkWell(
        onTap: items[i].onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF111827)
                : AppColors.gray50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(items[i].icon, size: 18, color: AppColors.blue600),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      items[i].label.toUpperCase(),
                      style: TextStyle(
                        color: Theme.of(context).hintColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      items[i].value,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: items[i].onTap != null
                            ? AppColors.blue600
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.current});
  final String current;

  @override
  Widget build(BuildContext context) {
    final currentIndex = _pipeline.indexOf(current);
    return Row(
      children: [
        for (int i = 0; i < _pipeline.length; i++) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: i <= currentIndex
                    ? const Color(0xFFDBEAFE)
                    : Theme.of(context).dividerColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Text(
                  _pipeline[i],
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    color: i <= currentIndex
                        ? AppColors.blue600
                        : Theme.of(context).hintColor,
                  ),
                ),
              ),
            ),
          ),
          if (i != _pipeline.length - 1)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Icon(
                Icons.arrow_forward,
                size: 14,
                color: AppColors.gray400,
              ),
            ),
        ],
      ],
    );
  }
}

String _shortDate(String? value) => fmtApiDate(value);

String _jobScheduleText(Job job) {
  if (job.scheduledDay != null) return fmtDmy(job.scheduledDay);
  final start = job.startDay;
  final end = job.endDay;
  if (start != null && end != null && start != end) {
    return '${fmtDmy(start)} → ${fmtDmy(end)}';
  }
  return fmtDmy(start ?? end);
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _JobDetailSkeleton extends StatelessWidget {
  const _JobDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          AppCard(child: ShimmerBox(height: 120)),
          SizedBox(height: 16),
          AppCard(child: ShimmerBox(height: 140)),
          SizedBox(height: 16),
          AppCard(child: ShimmerBox(height: 80)),
          SizedBox(height: 16),
          AppCard(child: ShimmerBox(height: 120)),
        ],
      ),
    );
  }
}
