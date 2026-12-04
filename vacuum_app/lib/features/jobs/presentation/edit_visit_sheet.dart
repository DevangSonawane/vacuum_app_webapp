import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/api_date.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dropdown_field.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/bottom_safe_area.dart';
import '../../../shared/widgets/date_input_field.dart';
import '../../plants/presentation/plant_picker.dart';
import '../../technicians/application/technicians_notifier.dart';
import '../application/jobs_notifier.dart';
import '../domain/job.dart';
import 'visit_constants.dart';

/// Office: edit / reschedule a visit (PUT /jobs/:id). Returns true if saved.
Future<bool> showEditVisitSheet(BuildContext context, Job job) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _EditVisitSheet(job: job),
  );
  return saved ?? false;
}

class _EditVisitSheet extends ConsumerStatefulWidget {
  const _EditVisitSheet({required this.job});

  final Job job;

  @override
  ConsumerState<_EditVisitSheet> createState() => _EditVisitSheetState();
}

class _EditVisitSheetState extends ConsumerState<_EditVisitSheet> {
  late final Job job = widget.job;
  late bool _range = job.scheduledDay == null && job.startDay != null;
  late DateTime? _date = job.scheduledDay ?? job.startDay;
  late DateTime? _start = job.startDay;
  late DateTime? _end = job.endDay;
  late String _visitStatus = _initialVisitStatus();
  late String _category = job.category.isEmpty ? 'Service' : job.category;
  late int? _plantId = job.plantId;
  late final _location = TextEditingController(text: job.plantLocation);
  late final _contact = TextEditingController(text: job.contactPerson);
  late final _phone = TextEditingController(text: job.contactPhone);
  late final _remarks = TextEditingController(text: job.remarks);
  late final Set<int> _techIds = {for (final t in job.technicians) t.id};
  List<({int id, String name})> _techs = const [];
  bool _saving = false;

  String _initialVisitStatus() {
    final v = job.visitStatusSet ?? job.visitStatus;
    return kEditableVisitStatuses.contains(v) ? v : 'Planned';
  }

  @override
  void initState() {
    super.initState();
    _loadTechs();
  }

  Future<void> _loadTechs() async {
    try {
      final list = await ref
          .read(techniciansRepositoryProvider)
          .fetchTechnicians(limit: 200, status: 'Active');
      if (!mounted) return;
      setState(() {
        _techs = [for (final t in list) (id: t.id, name: t.name)];
        // Keep currently assigned technicians even if inactive.
        for (final t in job.technicians) {
          if (!_techs.any((x) => x.id == t.id)) {
            _techs = [..._techs, (id: t.id, name: t.name)];
          }
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _techs = [for (final t in job.technicians) (id: t.id, name: t.name)];
      });
    }
  }

  @override
  void dispose() {
    _location.dispose();
    _contact.dispose();
    _phone.dispose();
    _remarks.dispose();
    super.dispose();
  }

  bool get _dateChanged {
    if (_range) {
      return _start != job.startDay ||
          _end != job.endDay ||
          job.scheduledDay != null;
    }
    return _date != job.scheduledDay;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_location.text.trim().isEmpty || _contact.text.trim().isEmpty) {
      AppToast.show(
        context,
        message: 'Plant location and client user name are required.',
        type: AppToastType.error,
      );
      return;
    }
    if (_range) {
      if (_start == null || _end == null) {
        AppToast.show(
          context,
          message: 'Enter both the start and end date.',
          type: AppToastType.error,
        );
        return;
      }
      if (_end!.isBefore(_start!)) {
        AppToast.show(
          context,
          message: 'End date must be on or after the start date.',
          type: AppToastType.error,
        );
        return;
      }
    }

    String? nz(String? v) => (v ?? '').trim().isEmpty ? null : v!.trim();
    final statusChanged = _visitStatus != _initialVisitStatus();
    final oldTechs = {for (final t in job.technicians) t.id};
    final techsChanged =
        oldTechs.length != _techIds.length || !oldTechs.containsAll(_techIds);

    final payload = <String, dynamic>{
      if (_dateChanged && !_range && _date != null)
        'scheduled_date': toApiDate(_date!),
      if (_dateChanged && _range) ...{
        'start_date': toApiDate(_start!),
        'end_date': toApiDate(_end!),
      },
      // Leaving visit_status out on a date change lets the backend mark the
      // visit Rescheduled.
      if (statusChanged) 'visit_status': _visitStatus,
      if (techsChanged) 'technician_ids': _techIds.toList(),
      if (_plantId != job.plantId && _plantId != null) 'plant_id': _plantId,
      if (_location.text.trim() != (job.plantLocation ?? ''))
        'plant_location': _location.text.trim(),
      if (_contact.text.trim() != (job.contactPerson ?? ''))
        'contact_person': _contact.text.trim(),
      if (_phone.text.trim() != (job.contactPhone ?? ''))
        'contact_phone': _phone.text.trim(),
      if (nz(_remarks.text) != job.remarks) 'remarks': _remarks.text.trim(),
      if (_category != job.category) 'category': _category,
    };

    if (payload.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }

    setState(() => _saving = true);
    final notifier = ref.read(jobsProvider.notifier);
    final ok = await notifier.updateJob(job.id, payload);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) {
      AppToast.show(
        context,
        message: notifier.lastError ?? 'Could not save the visit.',
        type: AppToastType.error,
      );
      return;
    }
    String msg = 'Visit updated';
    if (_dateChanged && !statusChanged) {
      msg = job.isAmcCalendarVisit
          ? 'Visit rescheduled. The AMC calendar was updated too.'
          : 'Visit rescheduled';
    }
    AppToast.show(context, message: msg, type: AppToastType.success);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final original = job.originalVisitDay;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Edit Visit', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '${job.id} · ${job.title}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: hint, fontSize: 12),
          ),
          if (original != null) ...[
            const SizedBox(height: 4),
            Text(
              'Originally planned: ${fmtDmy(original)}',
              style: TextStyle(color: hint, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Single day')),
              ButtonSegment(value: true, label: Text('Date range')),
            ],
            selected: {_range},
            onSelectionChanged: _saving
                ? null
                : (s) => setState(() {
                    _range = s.first;
                    if (_range) {
                      _start ??= _date;
                      _end ??= _date;
                    } else {
                      _date ??= _start;
                    }
                  }),
          ),
          const SizedBox(height: 12),
          if (!_range)
            DateInputField(
              label: 'Visit date',
              value: _date,
              enabled: !_saving,
              onChanged: (d) => setState(() => _date = d),
            )
          else
            Row(
              children: [
                Expanded(
                  child: DateInputField(
                    label: 'From',
                    value: _start,
                    enabled: !_saving,
                    onChanged: (d) => setState(() => _start = d),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DateInputField(
                    label: 'To',
                    value: _end,
                    enabled: !_saving,
                    onChanged: (d) => setState(() => _end = d),
                  ),
                ),
              ],
            ),
          if (_dateChanged && _visitStatus == _initialVisitStatus())
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                job.isAmcCalendarVisit
                    ? 'This visit will be marked Rescheduled, and AMC visit ${job.amcVisitNo} on the calendar moves too.'
                    : 'This visit will be marked Rescheduled.',
                style: const TextStyle(fontSize: 12, color: Color(0xFFB45309)),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppDropdownField<String>(
                  label: 'Visit status',
                  value: _visitStatus,
                  enabled: !_saving,
                  items: [
                    for (final s in kEditableVisitStatuses)
                      AppDropdownItem(value: s, label: s),
                  ],
                  onChanged: (v) =>
                      setState(() => _visitStatus = v ?? _visitStatus),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppDropdownField<String>(
                  label: 'Visit type',
                  value: _category,
                  enabled: !_saving,
                  items: [
                    for (final c in {...kVisitCategories, _category})
                      AppDropdownItem(value: c, label: c),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PlantPicker(
            label: 'Plant',
            clientId: job.clientId,
            value: _plantId,
            enabled: !_saving,
            allowNone: _plantId == null,
            onChanged: (p) => setState(() {
              _plantId = p?.id;
              if (p != null) {
                if ((p.location ?? '').isNotEmpty) _location.text = p.location!;
                if ((p.contactPerson ?? '').isNotEmpty) {
                  _contact.text = p.contactPerson!;
                }
                if ((p.contactPhone ?? '').isNotEmpty) {
                  _phone.text = p.contactPhone!;
                }
              }
            }),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _location,
            enabled: !_saving,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Plant location *'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _contact,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Client user name *',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _phone,
                  enabled: !_saving,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Contact no.'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Technicians',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          if (_techs.isEmpty)
            Text('Loading technicians…', style: TextStyle(color: hint))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in _techs)
                  FilterChip(
                    label: Text(t.name),
                    selected: _techIds.contains(t.id),
                    onSelected: _saving
                        ? null
                        : (v) => setState(() {
                            v ? _techIds.add(t.id) : _techIds.remove(t.id);
                          }),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _remarks,
            enabled: !_saving,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Remarks'),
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
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    label: 'Save',
                    expanded: true,
                    loading: _saving,
                    onPressed: _saving ? null : _save,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Office: correct which pumps were serviced on a visit
/// (PUT /jobs/:id/pumps). Returns true if saved.
Future<bool> showCorrectPumpsSheet(BuildContext context, Job job) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _CorrectPumpsSheet(job: job),
  );
  return saved ?? false;
}

class _CorrectPumpsSheet extends ConsumerStatefulWidget {
  const _CorrectPumpsSheet({required this.job});

  final Job job;

  @override
  ConsumerState<_CorrectPumpsSheet> createState() => _CorrectPumpsSheetState();
}

class _CorrectPumpsSheetState extends ConsumerState<_CorrectPumpsSheet> {
  late final Set<int> _ids = widget.job.servicedPumps.keys.toSet();
  late DateTime? _on = widget.job.servicedPumps.values.isNotEmpty
      ? widget.job.servicedPumps.values.first
      : (widget.job.visitDay ?? today());
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final notifier = ref.read(jobsProvider.notifier);
    final ok = await notifier.updateServicedPumps(
      widget.job.id,
      pumpIds: _ids.toList(),
      servicedOn: _on == null ? null : toApiDate(_on!),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    AppToast.show(
      context,
      message: ok
          ? 'Serviced pumps updated'
          : (notifier.lastError ?? 'Could not update pumps'),
      type: ok ? AppToastType.success : AppToastType.error,
    );
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Correct Serviced Pumps',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            job.category == 'Breakdown'
                ? 'Breakdown visit: dates are recorded as breakdown dates.'
                : 'This replaces the earlier record for this visit.',
            style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
          ),
          const SizedBox(height: 12),
          for (final p in job.amcPumps)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _ids.contains(p.id),
              title: Text(
                p.serialNumber.isEmpty ? 'Pump #${p.id}' : p.serialNumber,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: p.modelNumber.isEmpty ? null : Text(p.modelNumber),
              onChanged: _saving
                  ? null
                  : (v) => setState(() {
                      v == true ? _ids.add(p.id) : _ids.remove(p.id);
                    }),
            ),
          const SizedBox(height: 8),
          DateInputField(
            label: 'Serviced on',
            value: _on,
            enabled: !_saving,
            onChanged: (d) => setState(() => _on = d),
          ),
          const SizedBox(height: 20),
          BottomSafeArea(
            child: AppButton(
              label: 'Save',
              expanded: true,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}
