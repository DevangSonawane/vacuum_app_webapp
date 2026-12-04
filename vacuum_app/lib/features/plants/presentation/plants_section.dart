import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/error_message.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/shimmer_box.dart';
import '../../auth/application/auth_notifier.dart';
import '../data/plants_repository.dart';
import '../domain/plant.dart';
import 'plant_form_sheet.dart';

/// The "Plants" block on the client detail screen.
class PlantsSection extends ConsumerWidget {
  const PlantsSection({super.key, required this.clientId});

  final int clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = (ref.watch(authProvider).valueOrNull?.user?.role ?? '')
        .toLowerCase();
    final canEdit = const {'admin', 'manager', 'engineer'}.contains(role);
    final canDelete = const {'admin', 'manager'}.contains(role);
    final plants = ref.watch(clientPlantsProvider(clientId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Plants',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (canEdit)
              AppButton(
                label: '+ Add Plant',
                size: AppButtonSize.sm,
                onPressed: () =>
                    showPlantFormSheet(context, clientId: clientId),
              ),
          ],
        ),
        const SizedBox(height: 8),
        plants.when(
          loading: () => const AppCard(child: ShimmerBox(height: 70)),
          error: (e, _) => AppCard(
            child: Row(
              children: [
                Expanded(child: Text(friendlyErrorMessage(e))),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(clientPlantsProvider(clientId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppCard(
                child: Text(
                  'No plants yet. Add a plant before creating an AMC.',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              );
            }
            return Column(
              children: [
                for (final p in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PlantCard(
                      plant: p,
                      canEdit: canEdit,
                      canDelete: canDelete,
                      onEdit: () => showPlantFormSheet(
                        context,
                        clientId: clientId,
                        existing: p,
                      ),
                      onDelete: () => _delete(context, ref, p),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Plant p) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Plant',
      body: 'Delete ${p.plantName}? Plants used by an AMC cannot be deleted.',
      confirmLabel: 'Delete',
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(plantsRepositoryProvider).delete(p.id);
      ref.invalidate(clientPlantsProvider(clientId));
      if (!context.mounted) return;
      AppToast.show(
        context,
        message: 'Plant deleted',
        type: AppToastType.success,
      );
    } catch (e) {
      if (!context.mounted) return;
      AppToast.show(
        context,
        message: friendlyErrorMessage(e),
        type: AppToastType.error,
      );
    }
  }
}

class _PlantCard extends StatelessWidget {
  const _PlantCard({
    required this.plant,
    required this.canEdit,
    required this.canDelete,
    required this.onEdit,
    required this.onDelete,
  });

  final Plant plant;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFF3E8FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.factory_outlined,
              color: AppColors.purple500,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plant.plantName,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if ((plant.location ?? '').isNotEmpty)
                  Text(
                    plant.location!,
                    style: TextStyle(color: hint, fontSize: 12),
                  ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    if ((plant.region ?? '').isNotEmpty)
                      Text(
                        'Region: ${plant.region}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    if ((plant.contactPerson ?? '').isNotEmpty)
                      Text(
                        plant.contactPerson!,
                        style: const TextStyle(fontSize: 12),
                      ),
                    if ((plant.contactPhone ?? '').isNotEmpty)
                      InkWell(
                        onTap: () => launchUrl(
                          Uri(scheme: 'tel', path: plant.contactPhone),
                        ),
                        child: Text(
                          plant.contactPhone!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.blue600,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Text(
                      'AMCs: ${plant.amcCount}',
                      style: TextStyle(fontSize: 12, color: hint),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (canEdit || canDelete)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
              itemBuilder: (_) => [
                if (canEdit)
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                if (canDelete)
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
        ],
      ),
    );
  }
}
