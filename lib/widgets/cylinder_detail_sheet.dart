import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/qr_parser.dart';
import '../models/cylinder_transaction.dart';
import '../state/app_controller.dart';
import 'operation_sheets.dart';
import 'status_badge.dart';

/// "Tüp Sorgulama Kartı": Displays status badge, current holder/location,
/// last employee & timestamp, quick action buttons, and full history timeline.
Future<void> showCylinderDetailSheet({
  required BuildContext context,
  required AppController controller,
  required String cylinderId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _CylinderDetailSheet(
      controller: controller,
      cylinderId: cylinderId,
    ),
  );
}

class _CylinderDetailSheet extends StatelessWidget {
  const _CylinderDetailSheet({
    required this.controller,
    required this.cylinderId,
  });

  final AppController controller;
  final String cylinderId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final cylinder = controller.findCylinderById(cylinderId);
        if (cylinder == null) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Tüp kaydı bulunamadı.')),
          );
        }

        final gasTypeObj = controller.findGasTypeByName(cylinder.gasType);
        final locationDesc = controller.describeCylinderLocation(cylinder);
        final history = controller.transactionsForCylinder(cylinder.id);
        final isUrl = QrParser.isUrl(cylinder.rawQrValue);

        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                // Header: Serial + Status Badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cylinder.displayCode,
                            style: Theme.of(ctx)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 6),
                          GasTypePill(
                            gasType: cylinder.gasType,
                            volumeLiters: cylinder.volumeLiters,
                            color: gasTypeObj?.color ?? AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    CylinderStatusBadge(
                      status: cylinder.status,
                      locationType: cylinder.locationType,
                      large: true,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Info Summary Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _DetailRow(
                          icon: Icons.place_rounded,
                          label: 'Güncel Konum / Zimmet',
                          value: locationDesc,
                          valueBold: true,
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          icon: Icons.person_rounded,
                          label: 'Son İşlem Yapan',
                          value:
                              '${cylinder.lastUpdatedByName ?? "Bilinmiyor"} • ${DateFormatter.formatDateTime(cylinder.lastTransactionAt)}',
                        ),
                        const Divider(height: 20),
                        _DetailRow(
                          icon: isUrl
                              ? Icons.link_rounded
                              : Icons.qr_code_2_rounded,
                          label: 'Ham QR Kimliği',
                          value: cylinder.rawQrValue,
                          monospace: true,
                        ),
                        if (cylinder.notes != null &&
                            cylinder.notes!.isNotEmpty) ...[
                          const Divider(height: 20),
                          _DetailRow(
                            icon: Icons.notes_rounded,
                            label: 'Tüp Notu',
                            value: cylinder.notes!,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                Text(
                  'Hızlı El Terminali İşlemleri',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.55,
                  children: HandheldOperation.values.map((op) {
                    return FilledButton.tonalIcon(
                      onPressed: () => executeHandheldOperation(
                        context: ctx,
                        controller: controller,
                        operation: op,
                        targets: [cylinder],
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: op.color.withValues(alpha: 0.12),
                        foregroundColor: op.color,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: op.color.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                      icon: Icon(op.icon, size: 18),
                      label: Text(
                        switch (op) {
                          HandheldOperation.warehouseEntry => 'Depoya Giriş',
                          HandheldOperation.customerDelivery => 'Teslim Et',
                          HandheldOperation.emptyReturn => 'Boş İade Al',
                          HandheldOperation.refillComplete => 'Dolum Yap',
                        },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 22),
                Row(
                  children: [
                    Text(
                      'Geçmiş Hareketler',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      label: Text('${history.length} kayıt'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: Text('Henüz hareket kaydı yok.')),
                  )
                else
                  ...history.map((tx) => _HistoryTimelineItem(tx: tx)),
              ],
            );
          },
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueBold = false,
    this.monospace = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool valueBold;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                style: TextStyle(
                  fontSize: monospace ? 12.5 : 14.5,
                  fontFamily: monospace ? 'monospace' : null,
                  fontWeight: valueBold ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryTimelineItem extends StatelessWidget {
  const _HistoryTimelineItem({required this.tx});

  final CylinderTransaction tx;

  @override
  Widget build(BuildContext context) {
    final color = switch (tx.actionType) {
      TransactionActionType.customerDelivery ||
      TransactionActionType.customerDeliveryEmpty =>
        AppColors.statusCustomer,
      TransactionActionType.refillComplete ||
      TransactionActionType.warehouseInFull ||
      TransactionActionType.customerReturnFullVehicle ||
      TransactionActionType.customerReturnFullWarehouse =>
        AppColors.statusFull,
      TransactionActionType.customerReturnVehicle ||
      TransactionActionType.customerReturnWarehouse ||
      TransactionActionType.warehouseInEmpty =>
        AppColors.statusEmpty,
      TransactionActionType.register => AppColors.primary,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tx.actionType.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: color,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        Icon(
                          tx.isSynced
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_upload_outlined,
                          size: 16,
                          color: tx.isSynced
                              ? AppColors.online
                              : AppColors.statusVehicle,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${tx.userName} • ${DateFormatter.formatDateTime(tx.clientTimestamp)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (tx.customerName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Müşteri: ${tx.customerName}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.statusCustomer,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                    if (tx.notes != null && tx.notes!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        tx.notes!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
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
