// ignore_for_file: use_build_context_synchronously, dead_code

import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/api_date.dart';
import '../../../core/utils/excel_download.dart';
import '../../../core/utils/error_message.dart';
import '../../../core/utils/revenue.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_input.dart';
import '../../../shared/widgets/app_dropdown_field.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/bottom_safe_area.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/date_input_field.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/application/auth_notifier.dart';
import '../../clients/domain/client.dart';
import '../../clients/data/clients_repository.dart';
import '../../plants/presentation/plant_picker.dart';
import '../data/amc_repository.dart';
import '../application/amc_notifier.dart';
import '../domain/amc_contract.dart';

const _amcStatuses = ['Active', 'Expiring Soon', 'Expired'];
const _natures = ['Monthly', 'Bimonthly', 'Quarterly', 'Semester', 'Annually'];
const _natureMonths = <String, int>{
  'Monthly': 1,
  'Bimonthly': 2,
  'Quarterly': 3,
  'Semester': 6,
  'Annually': 12,
};
const _maxVisits = 8;

const _statusGrad = <String, List<Color>>{
  'Active': [AppColors.blue500, AppColors.blue600],
  'Expiring Soon': [AppColors.orange500, Color(0xFFEA580C)],
  'Expired': [AppColors.gray400, AppColors.gray500],
};

class AmcScreen extends ConsumerStatefulWidget {
  const AmcScreen({super.key});

  @override
  ConsumerState<AmcScreen> createState() => _AmcScreenState();
}

class _AmcScreenState extends ConsumerState<AmcScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      ref.read(amcProvider.notifier).search(query.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).valueOrNull?.user?.role ?? '';
    final canEdit = !['technician', 'labour'].contains(role);

    final state = ref.watch(amcProvider);

    return RefreshIndicator(
      onRefresh: () => ref.read(amcProvider.notifier).refresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2563EB), Color(0xFF0F172A)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.verified_user_outlined,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'AMC Contract',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w900),
                                ),
                                const Spacer(),
                                state.when(
                                  loading: () => const SizedBox.shrink(),
                                  error: (e, _) => const SizedBox.shrink(),
                                  data: (d) {
                                    final totalValue = d.items.fold<num>(
                                      0,
                                      (p, e) => p + e.value,
                                    );
                                    return Text(
                                      fmtRevenue(totalValue),
                                      style: TextStyle(
                                        color: Theme.of(context).hintColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Search contracts, review status, and jump into editing or email actions quickly.',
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
                  const SizedBox(height: 14),
                  state.when(
                    loading: () => const Text(
                      'Loading…',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    error: (e, _) => Text(
                      friendlyErrorMessage(e),
                      style: TextStyle(
                        color: Theme.of(context).hintColor,
                        fontSize: 12,
                      ),
                    ),
                    data: (_) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              children: [
                                AppButton(
                                  label: 'AMC Calendar',
                                  size: AppButtonSize.sm,
                                  variant: AppButtonVariant.secondary,
                                  leading: const Icon(
                                    Icons.calendar_month_outlined,
                                  ),
                                  onPressed: () =>
                                      context.push('/amc/calendar'),
                                ),
                                AppButton(
                                  label: 'Export',
                                  size: AppButtonSize.sm,
                                  variant: AppButtonVariant.secondary,
                                  leading: const Icon(Icons.download_outlined),
                                  onPressed: () => _openExportDialog(context),
                                ),
                                if (canEdit)
                                  AppButton(
                                    label: '+ Add Contract',
                                    size: AppButtonSize.sm,
                                    onPressed: () => context.push('/amc/new'),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearch,
                    decoration: const InputDecoration(
                      hintText: 'Search contracts...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            state.when(
              loading: () => const _AmcSkeleton(),
              error: (e, _) => EmptyState(
                icon: Icons.error_outline,
                title: 'Failed to load',
                description: friendlyErrorMessage(e),
              ),
              data: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FilterTabs(
                    value: data.statusFilter,
                    counts: {
                      for (final s in _amcStatuses)
                        s: data.items.where((c) => c.status == s).length,
                    },
                    onChanged: (s) =>
                        ref.read(amcProvider.notifier).setFilter(s),
                  ),
                  const SizedBox(height: 16),
                  if (data.items.isEmpty)
                    const EmptyState(
                      icon: Icons.verified_user_outlined,
                      title: 'No contracts found',
                      description: 'Add a contract or adjust the filter.',
                    )
                  else
                    Column(
                      children: [
                        for (final c in data.items) ...[
                          _AmcCard(
                            contract: c,
                            canEdit: canEdit,
                            onEdit: () => context.push('/amc/${c.id}/edit'),
                            onEmail: () => _openEmailDialog(context, c),
                            onDelete: () => _confirmDelete(context, ref, c),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AmcContract c,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Remove Contract',
      body:
          'Are you sure you want to delete ${c.title}? This cannot be undone.',
      confirmLabel: 'Remove',
    );
    if (!confirmed || !context.mounted) return;
    final notifier = ref.read(amcProvider.notifier);
    final ok = await notifier.deleteContract(c.id);
    if (!context.mounted) return;
    AppToast.show(
      context,
      message: ok
          ? 'Contract removed. Planned visits that never started were removed too.'
          : (notifier.lastError ?? 'Delete failed'),
      type: ok ? AppToastType.success : AppToastType.error,
    );
  }

  Future<void> _openEmailDialog(BuildContext context, AmcContract contract) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _AmcSendEmailDialog(
        contractId: contract.id,
        initialEmail: (contract.clientEmail ?? '').trim(),
        dio: ref.read(dioProvider),
      ),
    );
  }

  Future<void> _openExportDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _AmcExportDialog(dio: ref.read(dioProvider)),
    );
  }
}

class AmcCreateScreen extends ConsumerStatefulWidget {
  const AmcCreateScreen({super.key});

  @override
  ConsumerState<AmcCreateScreen> createState() => _AmcCreateScreenState();
}

class _AmcCreateScreenState extends ConsumerState<AmcCreateScreen> {
  Future<void> _closePage() async {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      context.go('/amc');
    }
  }

  Future<void> _showSendEmailDialog({
    required String contractId,
    required String initialEmail,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _AmcSendEmailDialog(
        contractId: contractId,
        initialEmail: initialEmail,
        dio: ref.read(dioProvider),
      ),
    );
    return;

    final emailController = TextEditingController(text: initialEmail);
    var sending = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final dialogNavigator = Navigator.of(dialogContext);
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> sendEmail() async {
              final email = emailController.text.trim();
              if (sending || email.isEmpty) return;
              setDialogState(() => sending = true);
              try {
                await ref
                    .read(amcRepositoryProvider)
                    .sendEmail(contractId, email);
                if (!mounted) return;
                AppToast.show(
                  context,
                  message: 'Email sent to client!',
                  type: AppToastType.success,
                );
                await Future<void>.delayed(const Duration(seconds: 1));
                if (!mounted) return;
                if (dialogNavigator.canPop()) {
                  dialogNavigator.pop();
                }
              } catch (err) {
                if (!mounted) return;
                AppToast.show(
                  context,
                  message: friendlyErrorMessage(err),
                  type: AppToastType.error,
                );
                if (mounted) {
                  setDialogState(() => sending = false);
                }
              }
            }

            final isDark = Theme.of(context).brightness == Brightness.dark;
            final media = MediaQuery.of(context);
            final width = media.size.width;
            final compact = width < 420;
            final dialogWidth = math.min(720.0, width - 32);

            return Dialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              backgroundColor: Theme.of(context).colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: SizedBox(
                width: dialogWidth,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    24,
                    24,
                    24,
                    20 + media.viewInsets.bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Send Contract Email',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: sending
                                ? null
                                : () => Navigator.of(dialogContext).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        height: 1,
                        width: double.infinity,
                        color: isDark
                            ? const Color(0xFF374151)
                            : const Color(0xFFE5E7EB),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.mail_outline_rounded,
                              color: Color(0xFF2563EB),
                              size: 24,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Send AMC confirmation to client',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: const Color(0xFF1D4ED8),
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Contract $contractId',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: const Color(0xFF2563EB),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppInput(
                        label: 'Client Email',
                        controller: emailController,
                        type: AppInputType.email,
                        placeholder: 'client@example.com',
                        enabled: !sending,
                      ),
                      const SizedBox(height: 24),
                      if (compact)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppButton(
                              label: sending ? 'Sending…' : 'Send Email',
                              leading: const Icon(Icons.mail_outline_rounded),
                              loading: sending,
                              expanded: true,
                              onPressed: sending ? null : sendEmail,
                            ),
                            const SizedBox(height: 12),
                            AppButton(
                              label: 'Skip',
                              variant: AppButtonVariant.secondary,
                              expanded: true,
                              onPressed: sending
                                  ? null
                                  : () => Navigator.of(dialogContext).pop(),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: AppButton(
                                label: sending ? 'Sending…' : 'Send Email',
                                leading: const Icon(Icons.mail_outline_rounded),
                                loading: sending,
                                expanded: true,
                                onPressed: sending ? null : sendEmail,
                              ),
                            ),
                            const SizedBox(width: 16),
                            SizedBox(
                              width: 120,
                              child: AppButton(
                                label: 'Skip',
                                variant: AppButtonVariant.secondary,
                                expanded: true,
                                onPressed: sending
                                    ? null
                                    : () => Navigator.of(dialogContext).pop(),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    emailController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _AmcFormSheet(
      asSheet: false,
      dio: ref.read(dioProvider),
      existing: null,
      onSubmit: (payload, isEdit, id) async {
        try {
          final created = await ref
              .read(amcProvider.notifier)
              .createWithResult(payload);
          if (!mounted) return;

          final sync = created.visitSync;
          AppToast.show(
            context,
            message: sync == null
                ? 'AMC contract created!'
                : 'AMC contract created. ${sync.describe()}.',
            type: AppToastType.success,
            duration: const Duration(seconds: 5),
          );
          await _showSendEmailDialog(
            contractId: created.id,
            initialEmail: (created.clientEmail ?? '').trim(),
          );
          if (!mounted) return;
          await _closePage();
        } catch (err) {
          if (!mounted) return;
          AppToast.show(
            context,
            message: friendlyErrorMessage(err),
            type: AppToastType.error,
          );
        }
      },
    );
  }
}

class AmcEditScreen extends ConsumerStatefulWidget {
  const AmcEditScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<AmcEditScreen> createState() => _AmcEditScreenState();
}

class _AmcEditScreenState extends ConsumerState<AmcEditScreen> {
  Future<AmcContract?>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<AmcContract?> _load() {
    return ref.read(amcProvider.notifier).fetchDetail(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<AmcContract?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final contract = snapshot.data;
          if (contract == null) {
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Contract not found',
              description: 'The AMC contract may have been deleted.',
            );
          }
          return _AmcFormSheet(
            asSheet: false,
            dio: ref.read(dioProvider),
            existing: contract,
            onSubmit: (payload, isEdit, id) async {
              final notifier = ref.read(amcProvider.notifier);
              notifier.lastVisitSync = null;
              final ok = await notifier.updateContract(id!, payload);
              if (!context.mounted) return;
              if (ok) {
                Navigator.of(context).pop();
              }
              final sync = notifier.lastVisitSync;
              AppToast.show(
                context,
                message: ok
                    ? (sync == null || sync.isEmpty
                          ? 'Contract updated!'
                          : 'Contract updated. ${sync.describe()}.')
                    : (notifier.lastError ?? 'Operation failed'),
                type: ok ? AppToastType.success : AppToastType.error,
                duration: const Duration(seconds: 5),
              );
            },
          );
        },
      ),
    );
  }
}

class _AmcSendEmailDialog extends StatefulWidget {
  const _AmcSendEmailDialog({
    required this.contractId,
    required this.initialEmail,
    required this.dio,
  });

  final String contractId;
  final String initialEmail;
  final Dio dio;

  @override
  State<_AmcSendEmailDialog> createState() => _AmcSendEmailDialogState();
}

class _AmcSendEmailDialogState extends State<_AmcSendEmailDialog> {
  late final TextEditingController _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  Timer? _autoCloseTimer;
  bool _sending = false;
  bool _sent = false;

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendEmail() async {
    final email = _emailController.text.trim();
    if (_sending || _sent || email.isEmpty) return;

    setState(() => _sending = true);
    try {
      await AmcRepository(dio: widget.dio).sendEmail(widget.contractId, email);
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Email sent to client!',
        type: AppToastType.success,
      );
      setState(() {
        _sending = false;
        _sent = true;
      });
      _autoCloseTimer?.cancel();
      _autoCloseTimer = Timer(const Duration(seconds: 1), () {
        if (!mounted) return;
        Navigator.of(context).pop();
      });
    } catch (err) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: friendlyErrorMessage(err),
        type: AppToastType.error,
      );
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final compact = width < 420;
    final dialogWidth = math.min(720.0, width - 32);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SizedBox(
        width: dialogWidth,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            20 + media.viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Send Contract Email',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _sending
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                height: 1,
                width: double.infinity,
                color: isDark
                    ? const Color(0xFF374151)
                    : const Color(0xFFE5E7EB),
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.mail_outline_rounded,
                      color: Color(0xFF2563EB),
                      size: 24,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Send AMC confirmation to client',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: const Color(0xFF1D4ED8),
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Contract ${widget.contractId}',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: const Color(0xFF2563EB)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (_sent)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle, color: Color(0xFF16A34A)),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Email sent successfully. Closing…',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                AppInput(
                  label: 'Client Email',
                  controller: _emailController,
                  type: AppInputType.email,
                  placeholder: 'client@example.com',
                  enabled: !_sending,
                ),
                const SizedBox(height: 24),
                if (compact)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppButton(
                        label: _sending ? 'Sending…' : 'Send Email',
                        leading: const Icon(Icons.mail_outline_rounded),
                        loading: _sending,
                        expanded: true,
                        onPressed: _sending ? null : _sendEmail,
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        label: 'Skip',
                        variant: AppButtonVariant.secondary,
                        expanded: true,
                        onPressed: _sending
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: AppButton(
                          label: _sending ? 'Sending…' : 'Send Email',
                          leading: const Icon(Icons.mail_outline_rounded),
                          loading: _sending,
                          expanded: true,
                          onPressed: _sending ? null : _sendEmail,
                        ),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 120,
                        child: AppButton(
                          label: 'Skip',
                          variant: AppButtonVariant.secondary,
                          expanded: true,
                          onPressed: _sending
                              ? null
                              : () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AmcExportDialog extends StatefulWidget {
  const _AmcExportDialog({required this.dio});

  final Dio dio;

  @override
  State<_AmcExportDialog> createState() => _AmcExportDialogState();
}

class _AmcExportDialogState extends State<_AmcExportDialog> {
  bool _loadingClients = true;
  bool _exporting = false;
  bool _full = true;
  bool _fy = true;
  late int _year = _defaultFyStart();
  String _status = '';
  int? _clientId;
  int? _plantId;
  List<Client> _clients = const [];
  String? _error;

  static int _defaultFyStart() {
    final now = DateTime.now();
    return now.month >= 4 ? now.year : now.year - 1;
  }

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  Future<void> _loadClients() async {
    setState(() {
      _loadingClients = true;
      _error = null;
    });
    try {
      final repo = ClientsRepository(dio: widget.dio);
      final clients = await repo.fetchClients(limit: 500, search: '', type: '');
      if (!mounted) return;
      setState(() => _clients = clients);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(err);
        _clients = const [];
      });
    } finally {
      if (mounted) setState(() => _loadingClients = false);
    }
  }

  String get _periodLabel {
    if (!_fy) return '$_year';
    final a = (_year % 100).toString().padLeft(2, '0');
    final b = ((_year + 1) % 100).toString().padLeft(2, '0');
    return 'FY$a-$b';
  }

  Future<void> _download() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await downloadAndOpenExcel(
        widget.dio,
        _full ? 'amc/export/full' : 'amc/export/excel',
        query: {
          'year': _year,
          'fy': _fy ? 1 : 0,
          'status': _status,
          'client_id': _clientId,
          'plant_id': _plantId,
        },
        fallbackFileName:
            'AMC_Calendar_$_periodLabel${_full ? '_Full' : ''}.xlsx',
      );
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Excel downloaded!',
        type: AppToastType.success,
      );
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    } catch (err) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: friendlyErrorMessage(err, fallback: 'Export failed'),
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = _defaultFyStart();
    final years = [for (var y = base - 3; y <= base + 1; y++) y];
    String yearLabel(int y) => _fy
        ? 'FY ${(y % 100).toString().padLeft(2, '0')}-${((y + 1) % 100).toString().padLeft(2, '0')}'
        : '$y';

    return AlertDialog(
      title: const Text('Export AMC Excel'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Full workbook')),
                  ButtonSegment(value: false, label: Text('Calendar only')),
                ],
                selected: {_full},
                onSelectionChanged: (v) => setState(() => _full = v.first),
              ),
              const SizedBox(height: 8),
              Text(
                _full
                    ? 'Office format: AMC register, Calender (per pump), Visit Planner, Visit Schedule, Month View and Region sheets.'
                    : 'The AMC calendar sheet only.',
                style: TextStyle(
                  color: Theme.of(context).hintColor,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: AppDropdownField<bool>(
                      label: 'Period',
                      value: _fy,
                      items: const [
                        AppDropdownItem(value: true, label: 'Financial year'),
                        AppDropdownItem(value: false, label: 'Calendar year'),
                      ],
                      onChanged: (v) => setState(() => _fy = v ?? true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppDropdownField<int>(
                      label: 'Year',
                      value: _year,
                      items: [
                        for (final y in years)
                          AppDropdownItem(value: y, label: yearLabel(y)),
                      ],
                      onChanged: (v) => setState(() => _year = v ?? _year),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppDropdownField<String>(
                label: 'Status',
                value: _status,
                items: const [
                  AppDropdownItem(value: '', label: 'All Statuses'),
                  AppDropdownItem(value: 'Active', label: 'Active'),
                  AppDropdownItem(
                    value: 'Expiring Soon',
                    label: 'Expiring Soon',
                  ),
                  AppDropdownItem(value: 'Expired', label: 'Expired'),
                ],
                onChanged: (value) => setState(() => _status = value ?? ''),
              ),
              const SizedBox(height: 12),
              AppDropdownField<int>(
                label: 'Client',
                value: _clientId,
                items: [
                  for (final client in _clients)
                    AppDropdownItem(value: client.id, label: client.name),
                ],
                allowNull: true,
                nullLabel: 'All Clients',
                onChanged: (value) => setState(() {
                  _clientId = value;
                  _plantId = null;
                }),
              ),
              if (_clientId != null) ...[
                const SizedBox(height: 12),
                PlantPicker(
                  label: 'Plant',
                  clientId: _clientId,
                  value: _plantId,
                  allowNone: true,
                  onChanged: (p) => setState(() => _plantId = p?.id),
                ),
              ],
              if (_loadingClients) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ] else if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _exporting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: _exporting ? 'Exporting…' : 'Download Excel',
          loading: _exporting,
          onPressed: _exporting ? null : _download,
        ),
      ],
    );
  }
}

class _FilterTabs extends StatelessWidget {
  const _FilterTabs({
    required this.value,
    required this.counts,
    required this.onChanged,
  });

  final String value;
  final Map<String, int> counts;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tabs = ['All', ..._amcStatuses];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final t in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => onChanged(t),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: value == t
                        ? (isDark ? AppColors.gray800 : const Color(0xFFDBEAFE))
                        : Colors.transparent,
                    border: Border.all(
                      color: Theme.of(
                        context,
                      ).dividerColor.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: value == t
                              ? (isDark ? Colors.white : AppColors.blue600)
                              : Theme.of(context).hintColor,
                        ),
                      ),
                      if (t != 'All') ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).dividerColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${counts[t] ?? 0}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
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

class _AmcCard extends StatelessWidget {
  const _AmcCard({
    required this.contract,
    required this.canEdit,
    required this.onEdit,
    required this.onEmail,
    required this.onDelete,
  });

  final AmcContract contract;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onEmail;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final grad =
        _statusGrad[contract.status] ?? [AppColors.gray400, AppColors.gray500];
    final plant = (contract.plantName ?? '').trim();
    final location = (contract.plantLocation ?? '').trim();
    return AppCard(
      hover: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    colors: grad,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contract.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contract.clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).hintColor,
                        fontSize: 12,
                      ),
                    ),
                    if (plant.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _Pill(
                        label: 'Plant: $plant',
                        bg: const Color(0xFFF3E8FF),
                        fg: AppColors.purple500,
                      ),
                    ],
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _Meta(icon: Icons.location_on_outlined, text: location),
                    ],
                    if ((contract.contactPerson ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      _Meta(
                        icon: Icons.person_outline,
                        text: [
                          contract.contactPerson!,
                          if ((contract.contactPhone ?? '').isNotEmpty)
                            contract.contactPhone!,
                        ].join(' · '),
                      ),
                    ],
                    if ((contract.clientEmail ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _Meta(
                        icon: Icons.mail_outline,
                        text: contract.clientEmail!.trim(),
                      ),
                    ],
                  ],
                ),
              ),
              StatusBadge(label: contract.status),
            ],
          ),
          const SizedBox(height: 12),
          _InfoGrid(contract: contract),
          if (contract.services.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in contract.services)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF111827)
                          : AppColors.gray100,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).dividerColor.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Text(
                      s,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (contract.pumps.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF111827)
                    : AppColors.gray50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pumps (${contract.pumps.length})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.gray500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < contract.pumps.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.precision_manufacturing_outlined,
                            size: 16,
                            color: AppColors.blue600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                contract.pumps[i].serialNumber.isEmpty
                                    ? '—'
                                    : contract.pumps[i].serialNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                contract.pumps[i].modelNumber.isEmpty
                                    ? '—'
                                    : contract.pumps[i].modelNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).hintColor,
                                ),
                              ),
                              if (contract.pumps[i].serviceDates.isNotEmpty)
                                Text(
                                  'Serviced: ${contract.pumps[i].serviceDates.map(fmtDmy).join(', ')}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context).hintColor,
                                  ),
                                ),
                              if (contract.pumps[i].breakdownDates.isNotEmpty)
                                Text(
                                  'Breakdown: ${contract.pumps[i].breakdownDates.map(fmtDmy).join(', ')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.red500,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (contract.pumps[i].nextService != null)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Next service',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Theme.of(context).hintColor,
                                ),
                              ),
                              Text(
                                fmtDmy(contract.pumps[i].nextService),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if ((contract.nextServiceDate ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: AppColors.gray400,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Next service: ${_shortDate(contract.nextServiceDate)}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.gray500,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if ((contract.lastServiceDate ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.history_outlined,
                  size: 14,
                  color: AppColors.gray400,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Last service: ${_shortDate(contract.lastServiceDate)}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.gray500,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (canEdit) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Edit',
                    variant: AppButtonVariant.secondary,
                    size: AppButtonSize.sm,
                    expanded: true,
                    onPressed: onEdit,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'Email',
                    variant: AppButtonVariant.secondary,
                    size: AppButtonSize.sm,
                    expanded: true,
                    leading: const Icon(Icons.mail_outline_rounded),
                    onPressed: onEmail,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'Delete',
                    variant: AppButtonVariant.danger,
                    size: AppButtonSize.sm,
                    expanded: true,
                    onPressed: onDelete,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.gray400),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.gray500),
          ),
        ),
      ],
    );
  }
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.contract});
  final AmcContract contract;

  @override
  Widget build(BuildContext context) {
    Widget item(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF111827)
              : AppColors.gray50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ],
        ),
      ),
    );

    return Column(
      children: [
        Row(
          children: [
            item('Start', _shortDate(contract.startDate)),
            const SizedBox(width: 10),
            item('End', _shortDate(contract.endDate)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            item('Value', fmtRevenue(contract.value)),
            const SizedBox(width: 10),
            item(
              'Days Left',
              contract.daysLeft == null ? '—' : '${contract.daysLeft} days',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            item('Reminder', '${contract.renewalReminderDays} days'),
            const SizedBox(width: 10),
            item(
              'Client Plant',
              (contract.plantName ?? '').trim().isEmpty
                  ? '—'
                  : contract.plantName!.trim(),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            item('Nature', contract.nature ?? '—'),
            const SizedBox(width: 10),
            item('Region', contract.region ?? '—'),
          ],
        ),
        if ((contract.createdByName ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              item('Created By', contract.createdByName!.trim()),
              const SizedBox(width: 10),
              const Expanded(child: SizedBox()),
            ],
          ),
        ],
        if (contract.visitCount != null ||
            contract.breakdownVisitCount != null ||
            contract.pumpsCount != null ||
            contract.perPumpPrice != null ||
            contract.totalPrice != null ||
            contract.gstPercent != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              item(
                'Visit Count',
                contract.visitCount == null ? '—' : '${contract.visitCount}',
              ),
              const SizedBox(width: 10),
              item(
                'Breakdown Visits',
                contract.breakdownVisitCount == null
                    ? '—'
                    : '${contract.breakdownVisitCount}',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              item(
                'Pumps Count',
                contract.pumpsCount == null ? '—' : '${contract.pumpsCount}',
              ),
              const SizedBox(width: 10),
              item(
                'Per Pump Price',
                contract.perPumpPrice == null
                    ? '—'
                    : fmtRevenue(contract.perPumpPrice!),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              item(
                'Total Price',
                contract.totalPrice == null
                    ? '—'
                    : fmtRevenue(contract.totalPrice!),
              ),
            ],
          ),
          if (contract.gstPercent != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                item('GST Percent', '${contract.gstPercent}%'),
                const SizedBox(width: 10),
                const Expanded(child: SizedBox()),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}

String _shortDate(String? iso) => fmtApiDate(iso);

class _AmcFormSheet extends StatefulWidget {
  const _AmcFormSheet({
    required this.dio,
    required this.existing,
    required this.onSubmit,
    this.asSheet = true,
  });

  final Dio dio;
  final AmcContract? existing;
  final Future<void> Function(
    Map<String, dynamic> payload,
    bool isEdit,
    String? id,
  )
  onSubmit;
  final bool asSheet;

  @override
  State<_AmcFormSheet> createState() => _AmcFormSheetState();
}

class _AmcFormSheetState extends State<_AmcFormSheet> {
  final _title = TextEditingController();
  final _poNumber = TextEditingController();
  final _value = TextEditingController();
  final _services = TextEditingController();
  final _visitCount = TextEditingController();
  final _breakdownVisitCount = TextEditingController();
  final _pumpsCount = TextEditingController();
  final _perPumpPrice = TextEditingController();
  final _totalPrice = TextEditingController();
  final _gstPercent = TextEditingController();
  final List<DateTime?> _serviceDates = List<DateTime?>.filled(
    _maxVisits,
    null,
  );
  int? _plantId;
  String? _legacyPlantName;
  String? _nature; // null = let the backend pick from visit count
  final List<_PumpEntry> _pumps = [];

  DateTime? _start;
  DateTime? _end;

  bool _loading = false;
  bool _fetching = true;

  int? _clientId;
  String _clientName = '';
  int _reminderDays = 30;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _title.text = e.title;
      _poNumber.text = e.poNumber ?? '';
      _plantId = e.plantId;
      _legacyPlantName = e.plantId == null ? e.plantName : null;
      _nature = _natures.contains(e.nature) ? e.nature : null;
      _value.text = e.value.toString();
      _reminderDays = e.renewalReminderDays;
      _services.text = e.services.join(', ');
      _start = _parse(e.startDate);
      _end = _parse(e.endDate);
      _clientId = e.clientId;
      _clientName = e.clientName;
      _visitCount.text = e.visitCount?.toString() ?? '';
      _breakdownVisitCount.text = e.breakdownVisitCount?.toString() ?? '';
      _pumpsCount.text = e.pumpsCount?.toString() ?? '';
      _perPumpPrice.text = e.perPumpPrice?.toString() ?? '';
      _totalPrice.text = e.totalPrice?.toString() ?? '';
      _gstPercent.text = e.gstPercent?.toString() ?? '';
      final days = e.serviceDays;
      for (var i = 0; i < _maxVisits; i++) {
        _serviceDates[i] = days[i];
      }
      _pumps.addAll(
        e.pumps.isEmpty
            ? const []
            : e.pumps
                  .map(
                    (pump) => _PumpEntry(
                      id: pump.id,
                      serial: pump.serialNumber,
                      model: pump.modelNumber,
                    ),
                  )
                  .toList(),
      );
    }
    if (_pumps.isEmpty) {
      _pumps.add(_PumpEntry());
    }
    _loadClients();
  }

  @override
  void dispose() {
    _title.dispose();
    _poNumber.dispose();
    _value.dispose();
    _services.dispose();
    _visitCount.dispose();
    _breakdownVisitCount.dispose();
    _pumpsCount.dispose();
    _perPumpPrice.dispose();
    _totalPrice.dispose();
    _gstPercent.dispose();
    for (final pump in _pumps) {
      pump.dispose();
    }
    super.dispose();
  }

  DateTime? _parse(String? iso) => apiDate(iso);

  int? _parseInt(TextEditingController ctrl) {
    final text = ctrl.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  num? _parseNum(TextEditingController ctrl) {
    final text = ctrl.text.trim();
    if (text.isEmpty) return null;
    return num.tryParse(text);
  }

  DateTime _autoEndDate(DateTime start) {
    final end = DateTime(start.year + 1, start.month, start.day);
    return end.subtract(const Duration(days: 1));
  }

  void _syncAutoServiceDates() {
    final start = _start;
    final end = _end;
    final visits = _parseInt(_visitCount) ?? 0;

    if (start == null || end == null || visits <= 0) return;

    final totalMonths =
        ((end.year - start.year) * 12) + (end.month - start.month);
    final interval =
        _natureMonths[_nature] ?? math.max(1, (totalMonths / visits).round());
    final maxVisits = math.min(visits, _maxVisits);
    final dates = List<DateTime?>.filled(_maxVisits, null);

    for (var i = 0; i < maxVisits; i++) {
      dates[i] = DateTime(
        start.year,
        start.month + (interval * (i + 1)),
        start.day,
      );
    }

    setState(() {
      for (var i = 0; i < maxVisits; i++) {
        _serviceDates[i] = dates[i];
      }
    });
  }

  void _recalculateCommercials() {
    final pumps = _parseNum(_pumpsCount) ?? 0;
    final perPump = _parseNum(_perPumpPrice) ?? 0;
    final gst = _parseNum(_gstPercent) ?? 0;
    final total = pumps * perPump;
    final value = total + (total * (gst / 100));

    _totalPrice.text = total == 0 ? '' : total.toStringAsFixed(0);
    _value.text = value == 0 ? '' : value.toStringAsFixed(0);
  }

  void _addPump() {
    setState(() => _pumps.add(_PumpEntry()));
  }

  Future<void> _removePump(int index) async {
    final pump = _pumps[index];
    if (pump.id != null) {
      final ok = await showConfirmDialog(
        context,
        title: 'Remove pump',
        body:
            'Removing ${pump.serial.text.trim().isEmpty ? 'this pump' : pump.serial.text.trim()} will delete its service history when you save.',
        confirmLabel: 'Remove',
      );
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    if (_pumps.length == 1) {
      // Replace rather than clear, so a removed pump's id isn't reused.
      setState(() {
        _pumps.removeAt(0).dispose();
        _pumps.add(_PumpEntry());
      });
      return;
    }
    setState(() {
      _pumps.removeAt(index).dispose();
    });
  }

  Future<void> _loadClients() async {
    setState(() => _fetching = true);
    try {
      if (widget.existing != null) {
        _clientId ??= widget.existing!.clientId;
        if (_clientName.trim().isEmpty) {
          _clientName = widget.existing!.clientName;
        }
      }
    } catch (_) {
      // ignore; the searchable picker will surface its own loading state
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (_clientId == null ||
        _title.text.trim().isEmpty ||
        _start == null ||
        _end == null) {
      AppToast.show(
        context,
        message: 'Client, title, start and end dates are required.',
        type: AppToastType.error,
      );
      return;
    }

    if (_plantId == null) {
      AppToast.show(
        context,
        message: 'Select the plant for this AMC (or add one with "New plant").',
        type: AppToastType.error,
      );
      return;
    }

    if (_end!.isBefore(_start!)) {
      AppToast.show(
        context,
        message: 'End date must be after the start date.',
        type: AppToastType.error,
      );
      return;
    }

    final visitCount = _parseInt(_visitCount);
    if (_visitCount.text.trim().isNotEmpty &&
        (visitCount == null || visitCount < 1 || visitCount > _maxVisits)) {
      AppToast.show(
        context,
        message: 'Visit count must be between 1 and $_maxVisits.',
        type: AppToastType.error,
      );
      return;
    }

    final requiredVisits = math.min(visitCount ?? 0, _maxVisits);
    for (var i = 0; i < requiredVisits; i++) {
      if (_serviceDates[i] == null) {
        AppToast.show(
          context,
          message: 'Visit ${i + 1} date is required ($requiredVisits visits).',
          type: AppToastType.error,
        );
        return;
      }
    }

    setState(() => _loading = true);
    final pumps = _pumps
        .where(
          (pump) =>
              pump.serial.text.trim().isNotEmpty ||
              pump.model.text.trim().isNotEmpty,
        )
        .map(
          (pump) => {
            // Sending the id keeps the pump's service history.
            'id': ?pump.id,
            'serial_number': pump.serial.text.trim(),
            'model_number': pump.model.text.trim(),
          },
        )
        .toList(growable: false);
    final payload = <String, dynamic>{
      'client_id': _clientId,
      'title': _title.text.trim(),
      if (_poNumber.text.trim().isNotEmpty) 'po_number': _poNumber.text.trim(),
      'plant_id': _plantId,
      if (_nature != null) 'nature': _nature,
      'start_date': toApiDate(_start!),
      'end_date': toApiDate(_end!),
      if (_visitCount.text.trim().isNotEmpty)
        'visit_count': _parseInt(_visitCount),
      if (_breakdownVisitCount.text.trim().isNotEmpty)
        'breakdown_visit_count': _parseInt(_breakdownVisitCount),
      if (_pumpsCount.text.trim().isNotEmpty)
        'pumps_count': _parseInt(_pumpsCount),
      if (_perPumpPrice.text.trim().isNotEmpty)
        'per_pump_price': _parseNum(_perPumpPrice),
      if (_totalPrice.text.trim().isNotEmpty)
        'total_price': _parseNum(_totalPrice),
      if (_gstPercent.text.trim().isNotEmpty)
        'gst_percent': _parseNum(_gstPercent),
      'value': _parseNum(_value) ?? 0,
      'renewal_reminder_days': _reminderDays,
      'services': _services.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      'pumps': pumps,
    };

    // Dates beyond the visit count are cleared so the calendar removes them.
    for (var i = 0; i < _maxVisits; i++) {
      final date = i < requiredVisits ? _serviceDates[i] : null;
      if (date != null) {
        payload['service_date_${i + 1}'] = toApiDate(date);
      } else if (_isEdit && requiredVisits > 0) {
        payload['service_date_${i + 1}'] = null;
      }
    }

    await widget.onSubmit(payload, _isEdit, widget.existing?.id);
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    void close() {
      final nav = Navigator.of(context);
      if (nav.canPop()) {
        nav.pop();
      } else {
        context.go('/amc');
      }
    }

    Widget content(ScrollController? scroll) => SingleChildScrollView(
      controller: scroll,
      padding: EdgeInsets.fromLTRB(
        16,
        widget.asSheet ? 0 : 16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: !widget.asSheet,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.asSheet) ...[
              Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: _loading ? null : close,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Text(
                    _isEdit ? 'Edit Contract' : 'Add Contract',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ] else ...[
              Text(
                _isEdit ? 'Edit Contract' : 'Add Contract',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
            ],
            if (_fetching)
              const AppCard(child: ShimmerBox(height: 120))
            else ...[
              if (!_isEdit) ...[
                _InfoBanner(
                  text:
                      'On creation, confirmation email is sent to the client automatically. AMC service reminders are then sent to the client and admin 30, 15, and 7 days before each scheduled visit.',
                ),
                const SizedBox(height: 12),
                _clientSelector(),
                const SizedBox(height: 12),
              ] else ...[
                _ReadOnlyField(label: 'Client', value: _clientName),
                const SizedBox(height: 12),
              ],
              _field('Title *', _title, hint: 'Annual Maintenance'),
              const SizedBox(height: 12),
              PlantPicker(
                clientId: _clientId,
                value: _plantId,
                enabled: !_loading,
                onChanged: (p) => setState(() => _plantId = p?.id),
              ),
              if (_plantId == null && (_legacyPlantName ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Old plant name on this contract: "$_legacyPlantName". Pick or add the matching plant.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              _field(
                'PO Number (Excel register only)',
                _poNumber,
                hint: '4540382580',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _datePicker(context, 'Start Date *', _start, (v) {
                      setState(() {
                        _start = v;
                        if (v != null) {
                          _end = _autoEndDate(v);
                        }
                      });
                      _syncAutoServiceDates();
                    }),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _datePicker(context, 'End Date *', _end, (v) {
                      setState(() => _end = v);
                      _syncAutoServiceDates();
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      'Visit Count (1–$_maxVisits)',
                      _visitCount,
                      hint: '4',
                      keyboard: TextInputType.number,
                      onChanged: (_) {
                        _recalculateCommercials();
                        _syncAutoServiceDates();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      'Breakdown Visit Count',
                      _breakdownVisitCount,
                      hint: '2',
                      keyboard: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppDropdownField<String>(
                label: 'Nature',
                value: _nature,
                allowNull: true,
                nullLabel: 'Auto (from visit count)',
                enabled: !_loading,
                items: [
                  for (final n in _natures) AppDropdownItem(value: n, label: n),
                ],
                onChanged: (v) {
                  setState(() => _nature = v);
                  _syncAutoServiceDates();
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      'Pumps Count',
                      _pumpsCount,
                      hint: '4',
                      keyboard: TextInputType.number,
                      onChanged: (_) => _recalculateCommercials(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _pumpEntriesSection(),
              const SizedBox(height: 12),
              _serviceDatesSection(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      'Per Pump Price (₹)',
                      _perPumpPrice,
                      hint: '18000',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _recalculateCommercials(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      'Total Price (₹)',
                      _totalPrice,
                      hint: '72000',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      readOnly: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      'GST Percent',
                      _gstPercent,
                      hint: '18',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _recalculateCommercials(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      'Contract Value (₹) *',
                      _value,
                      hint: '84720',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      readOnly: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _reminderDropdown(),
              const SizedBox(height: 12),
              _field(
                'Services (comma-separated)',
                _services,
                hint: 'Quarterly visit, Filter change',
                lines: 2,
              ),
              const SizedBox(height: 20),
              BottomSafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Cancel',
                        variant: AppButtonVariant.secondary,
                        expanded: true,
                        onPressed: _loading ? null : close,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppButton(
                        label: _isEdit ? 'Update' : 'Create',
                        expanded: true,
                        loading: _loading,
                        onPressed: _loading ? null : _submit,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (!widget.asSheet) return content(null);

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.6,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) => content(scroll),
    );
  }

  Widget _clientSelector() {
    final hasSelection = _clientId != null && _clientName.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Client *',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _loading
              ? null
              : () async {
                  final selected = await showModalBottomSheet<_ClientChoice>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    useSafeArea: true,
                    builder: (ctx) => _ClientSearchPickerSheet(
                      dio: widget.dio,
                      initialClientId: _clientId,
                    ),
                  );
                  if (selected == null || !mounted) return;
                  setState(() {
                    if (_clientId != selected.id) _plantId = null;
                    _clientId = selected.id;
                    _clientName = selected.name;
                  });
                },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF374151)
                    : AppColors.gray200,
              ),
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF0B1220)
                  : AppColors.gray50,
            ),
            child: Row(
              children: [
                const Icon(Icons.search, size: 16, color: AppColors.gray400),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasSelection ? _clientName : 'Search and select a client',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasSelection ? null : AppColors.gray400,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _reminderDropdown() {
    const options = [15, 30, 60, 90];
    return AppDropdownField<int>(
      label: 'Renewal Reminder',
      value: options.contains(_reminderDays) ? _reminderDays : 30,
      items: [
        for (final d in options) AppDropdownItem(value: d, label: '$d days'),
      ],
      enabled: !_loading,
      onChanged: (v) => setState(() => _reminderDays = v ?? 30),
    );
  }

  Widget _serviceDatesSection() {
    final visits = math.min(_parseInt(_visitCount) ?? 0, _maxVisits);
    if (visits <= 0 || _start == null) return const SizedBox.shrink();

    Widget row(int leftIndex, [int? rightIndex]) {
      return Row(
        children: [
          Expanded(
            child: _datePicker(
              context,
              'Visit ${leftIndex + 1}',
              _serviceDates[leftIndex],
              (v) => setState(() => _serviceDates[leftIndex] = v),
            ),
          ),
          if (rightIndex != null) ...[
            const SizedBox(width: 12),
            Expanded(
              child: _datePicker(
                context,
                'Visit ${rightIndex + 1}',
                _serviceDates[rightIndex],
                (v) => setState(() => _serviceDates[rightIndex] = v),
              ),
            ),
          ] else
            const Expanded(child: SizedBox()),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Visit Dates',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 2),
        Text(
          'Each date becomes a planned visit on the Visit Schedule. Changing a date here moves that visit.',
          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 11),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF0F172A)
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF1F2937)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < visits; i += 2) ...[
                row(i, i + 1 < visits ? i + 1 : null),
                if (i + 2 < visits) const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _pumpEntriesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pumps',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            TextButton.icon(
              onPressed: _loading ? null : _addPump,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add Pump'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Column(
          children: [
            for (var i = 0; i < _pumps.length; i++) ...[
              _pumpRow(i),
              if (i + 1 < _pumps.length) const SizedBox(height: 10),
            ],
          ],
        ),
      ],
    );
  }

  Widget _pumpRow(int index) {
    final pump = _pumps[index];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF0F172A)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1F2937)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Pump ${index + 1}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Remove pump',
                onPressed: _loading ? null : () => _removePump(index),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _pumpField(
                  label: 'Pump Serial Number',
                  controller: pump.serial,
                  hint: 'VVD/5530',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _pumpField(
                  label: 'Model Number',
                  controller: pump.model,
                  hint: 'CRI 5HP',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pumpField({
    required String label,
    required TextEditingController controller,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: !_loading,
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    String? hint,
    TextInputType? keyboard,
    int lines = 1,
    bool readOnly = false,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          enabled: readOnly ? true : !_loading,
          readOnly: readOnly,
          keyboardType: keyboard,
          maxLines: lines,
          decoration: InputDecoration(hintText: hint),
          onChanged: readOnly ? null : onChanged,
        ),
      ],
    );
  }

  Widget _datePicker(
    BuildContext context,
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onPicked,
  ) {
    return DateInputField(
      label: label,
      value: value,
      enabled: !_loading,
      onChanged: onPicked,
    );
  }
}

class _ClientChoice {
  const _ClientChoice({required this.id, required this.name});

  final int id;
  final String name;
}

class _PumpEntry {
  _PumpEntry({this.id, String serial = '', String model = ''})
    : serial = TextEditingController(text: serial),
      model = TextEditingController(text: model);

  /// Server id of an existing pump; null for a new one.
  final int? id;
  final TextEditingController serial;
  final TextEditingController model;

  void clear() {
    serial.clear();
    model.clear();
  }

  void dispose() {
    serial.dispose();
    model.dispose();
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF374151)
                  : AppColors.gray200,
            ),
            borderRadius: BorderRadius.circular(12),
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF0B1220)
                : AppColors.gray50,
          ),
          child: Text(
            value.isEmpty ? '—' : value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: value.isEmpty ? AppColors.gray400 : null),
          ),
        ),
      ],
    );
  }
}

class _ClientSearchPickerSheet extends StatefulWidget {
  const _ClientSearchPickerSheet({
    required this.dio,
    required this.initialClientId,
  });

  final Dio dio;
  final int? initialClientId;

  @override
  State<_ClientSearchPickerSheet> createState() =>
      _ClientSearchPickerSheetState();
}

class _ClientSearchPickerSheetState extends State<_ClientSearchPickerSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  List<Client> _clients = const [];
  int? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialClientId;
    _loadClients();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadClients({String search = ''}) async {
    setState(() => _loading = true);
    try {
      final repo = ClientsRepository(dio: widget.dio);
      final clients = await repo.fetchClients(
        limit: 100,
        search: search,
        type: '',
      );
      if (!mounted) return;
      setState(() {
        _clients = clients;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _clients = const [];
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _loadClients(search: value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedId;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: const InputDecoration(
                    hintText: 'Search clients by name...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : _clients.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('No clients found'),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _clients.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final client = _clients[index];
                          final isSelected = selected == client.id;
                          return ListTile(
                            title: Text(
                              client.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              'ID ${client.id}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle,
                                    color: AppColors.blue600,
                                  )
                                : const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).pop(
                              _ClientChoice(id: client.id, name: client.name),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFDBEAFE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.blue600, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.blue600,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmcSkeleton extends StatelessWidget {
  const _AmcSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: const [
            Expanded(child: ShimmerBox(height: 36, borderRadius: 999)),
            SizedBox(width: 8),
            Expanded(child: ShimmerBox(height: 36, borderRadius: 999)),
          ],
        ),
        const SizedBox(height: 16),
        for (int i = 0; i < 6; i++) ...[
          const AppCard(child: ShimmerBox(height: 180)),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
