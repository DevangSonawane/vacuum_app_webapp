import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/error_message.dart';
import '../../../shared/widgets/app_dropdown_field.dart';
import '../../auth/application/auth_notifier.dart';
import '../data/plants_repository.dart';
import '../domain/plant.dart';
import 'plant_form_sheet.dart';

/// Dropdown of a client's plants with an "Add plant" shortcut.
/// [onChanged] gets the full [Plant] so forms can prefill location/contact.
class PlantPicker extends ConsumerWidget {
  const PlantPicker({
    super.key,
    required this.clientId,
    required this.value,
    required this.onChanged,
    this.label = 'Plant *',
    this.enabled = true,
    this.allowNone = false,
  });

  final int? clientId;
  final int? value;
  final ValueChanged<Plant?> onChanged;
  final String label;
  final bool enabled;
  final bool allowNone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientId = this.clientId;
    if (clientId == null) {
      return AppDropdownField<int>(
        label: label,
        value: null,
        items: const [],
        enabled: false,
        allowNull: true,
        nullLabel: 'Select a client first',
        onChanged: (_) {},
      );
    }

    final role = (ref.watch(authProvider).valueOrNull?.user?.role ?? '')
        .toLowerCase();
    final canAdd = const {'admin', 'manager', 'engineer'}.contains(role);
    final plants = ref.watch(clientPlantsProvider(clientId));

    return plants.when(
      loading: () => AppDropdownField<int>(
        label: label,
        value: null,
        items: const [],
        enabled: false,
        allowNull: true,
        nullLabel: 'Loading plants…',
        onChanged: (_) {},
      ),
      error: (e, _) => Text(
        friendlyErrorMessage(e),
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
      data: (list) {
        final hasValue = value != null && list.any((p) => p.id == value);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppDropdownField<int>(
              label: label,
              value: hasValue ? value : null,
              items: [
                for (final p in list)
                  AppDropdownItem(value: p.id, label: p.label),
              ],
              enabled: enabled && list.isNotEmpty,
              allowNull: allowNone || !hasValue,
              nullLabel: list.isEmpty
                  ? 'This client has no plants yet'
                  : (allowNone ? '— No plant —' : '— Select plant —'),
              onChanged: (id) {
                Plant? picked;
                for (final p in list) {
                  if (p.id == id) picked = p;
                }
                onChanged(picked);
              },
            ),
            if (canAdd && enabled)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('New plant'),
                  onPressed: () async {
                    final created = await showPlantFormSheet(
                      context,
                      clientId: clientId,
                    );
                    if (created != null) onChanged(created);
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
