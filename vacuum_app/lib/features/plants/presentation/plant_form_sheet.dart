import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/error_message.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/bottom_safe_area.dart';
import '../data/plants_repository.dart';
import '../domain/plant.dart';

/// Opens the create / edit plant form. Returns the saved plant (create) or
/// the existing plant (edit), or null if cancelled.
Future<Plant?> showPlantFormSheet(
  BuildContext context, {
  required int clientId,
  Plant? existing,
}) {
  return showModalBottomSheet<Plant>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _PlantFormSheet(clientId: clientId, existing: existing),
  );
}

class _PlantFormSheet extends ConsumerStatefulWidget {
  const _PlantFormSheet({required this.clientId, this.existing});

  final int clientId;
  final Plant? existing;

  @override
  ConsumerState<_PlantFormSheet> createState() => _PlantFormSheetState();
}

class _PlantFormSheetState extends ConsumerState<_PlantFormSheet> {
  late final _name = TextEditingController(text: widget.existing?.plantName);
  late final _location = TextEditingController(text: widget.existing?.location);
  late final _region = TextEditingController(text: widget.existing?.region);
  late final _contact = TextEditingController(
    text: widget.existing?.contactPerson,
  );
  late final _phone = TextEditingController(
    text: widget.existing?.contactPhone,
  );
  late final _email = TextEditingController(
    text: widget.existing?.contactEmail,
  );

  bool _saving = false;
  Set<String> _invalid = {};

  @override
  void dispose() {
    for (final c in [_name, _location, _region, _contact, _phone, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final missing = <String>{
      if (_name.text.trim().isEmpty) 'plant_name',
      if (_location.text.trim().isEmpty) 'location',
      if (_contact.text.trim().isEmpty) 'contact_person',
    };
    if (missing.isNotEmpty) {
      setState(() => _invalid = missing);
      AppToast.show(
        context,
        message: 'Plant name, location and contact person are required.',
        type: AppToastType.error,
      );
      return;
    }

    final payload = <String, dynamic>{
      'plant_name': _name.text.trim(),
      'location': _location.text.trim(),
      'region': _region.text.trim(),
      'contact_person': _contact.text.trim(),
      'contact_phone': _phone.text.trim(),
      'contact_email': _email.text.trim(),
    };

    setState(() {
      _saving = true;
      _invalid = {};
    });
    final repo = ref.read(plantsRepositoryProvider);
    try {
      final existing = widget.existing;
      Plant result;
      if (existing == null) {
        result = await repo.create({'client_id': widget.clientId, ...payload});
      } else {
        await repo.update(existing.id, payload);
        result = existing;
      }
      ref.invalidate(clientPlantsProvider(widget.clientId));
      if (!mounted) return;
      AppToast.show(
        context,
        message: existing == null ? 'Plant added' : 'Plant updated',
        type: AppToastType.success,
      );
      Navigator.of(context).pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _invalid = errorFieldsOf(e).toSet();
      });
      AppToast.show(
        context,
        message: friendlyErrorMessage(e),
        type: AppToastType.error,
      );
    }
  }

  Widget _field(
    String label,
    TextEditingController c,
    String key, {
    String? hint,
    TextInputType? keyboard,
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        enabled: !_saving,
        keyboardType: keyboard,
        maxLines: lines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: _invalid.contains(key) ? 'Required' : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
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
            isEdit ? 'Edit Plant' : 'Add Plant',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (isEdit) ...[
            const SizedBox(height: 6),
            Text(
              'Location and contact changes also update visits at this plant that have not started yet.',
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 16),
          _field('Plant name *', _name, 'plant_name', hint: 'Kurkumbh 1'),
          _field(
            'Plant location *',
            _location,
            'location',
            hint: 'Plot 12, MIDC Kurkumbh',
            lines: 2,
          ),
          _field('Region', _region, 'region', hint: 'Pune'),
          _field(
            'Client user name (contact person) *',
            _contact,
            'contact_person',
          ),
          _field(
            'Contact phone',
            _phone,
            'contact_phone',
            keyboard: TextInputType.phone,
          ),
          _field(
            'Contact email',
            _email,
            'contact_email',
            keyboard: TextInputType.emailAddress,
          ),
          const SizedBox(height: 8),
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
                        : () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    label: isEdit ? 'Save' : 'Add Plant',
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
