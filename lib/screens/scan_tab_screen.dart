import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/feedback_service.dart';
import '../state/app_controller.dart';
import '../widgets/cylinder_detail_sheet.dart';
import '../widgets/manual_qr_entry_dialog.dart';
import '../widgets/operation_sheets.dart';
import '../widgets/quick_register_cylinder_sheet.dart';
import '../widgets/status_badge.dart';
import 'customer_delivery_exchange_screen.dart';
import 'qr_scanner_screen.dart';

class ScanTabScreen extends StatelessWidget {
  const ScanTabScreen({super.key, required this.controller});

  final AppController controller;

  Future<void> _openScanner(
    BuildContext context, {
    bool serialMode = false,
    HandheldOperation? presetOperation,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QrScannerScreen(
          controller: controller,
          initialSerialMode: serialMode,
          presetOperation: presetOperation,
        ),
      ),
    );
  }

  Future<void> _handleManualLookup(BuildContext context) async {
    final rawQr = await showManualQrEntrySheet(
      context: context,
      controller: controller,
    );
    if (rawQr == null || !context.mounted) return;

    var cylinder = controller.findCylinderByRawQr(rawQr);
    if (cylinder == null) {
      await FeedbackService.instance.playNewCylinder();
      if (!context.mounted) return;
      cylinder = await showQuickRegisterCylinderSheet(
        context: context,
        controller: controller,
        rawQrValue: rawQr,
      );
      if (cylinder == null || !context.mounted) return;
    } else {
      await FeedbackService.instance.playScanSuccess();
    }

    if (!context.mounted) return;
    await showCylinderDetailSheet(
      context: context,
      controller: controller,
      cylinderId: cylinder.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recentCylinders = controller.cylinders.take(6).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // Live Quick Counters
        Row(
          children: [
            Expanded(
              child: _QuickKpi(
                label: 'Depo Dolu',
                count: controller.warehouseFullCount,
                color: AppColors.statusFull,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickKpi(
                label: 'Depo Boş',
                count: controller.warehouseEmptyCount,
                color: AppColors.statusEmpty,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickKpi(
                label: 'Zimmetli',
                count: controller.customerCustodyCount,
                color: AppColors.statusCustomer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickKpi(
                label: 'Aracımda',
                count: controller.currentUserVehicleCount,
                color: AppColors.statusVehicle,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Giant Industrial Primary "QR Kod Okut" Hero Button
        Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(22),
          elevation: 2,
          child: InkWell(
            onTap: () => _openScanner(context),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: Colors.black,
                      size: 38,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'QR KOD OKUT',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tekli Sorgulama veya Seri Okutma • Flaş destekli',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Secondary Quick Row: Serial Scan & Manual QR Entry
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _openScanner(context, serialMode: true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.burst_mode_rounded),
                label: const Text(
                  'Seri Okutma',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _handleManualLookup(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.keyboard_rounded),
                label: const Text('Manuel QR Gir'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 22),
        Text(
          'Hızlı El Terminali İşlemleri (Seri Okutma)',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),

        // 4 Core Handheld Workflow Launch Cards
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.28,
          children: HandheldOperation.values.map((op) {
            return _WorkflowActionCard(
              operation: op,
              onTap: () {
                if (op == HandheldOperation.customerDelivery) {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CustomerDeliveryExchangeScreen(
                        controller: controller,
                      ),
                    ),
                  );
                } else {
                  _openScanner(
                    context,
                    serialMode: true,
                    presetOperation: op,
                  );
                }
              },
            );
          }).toList(),
        ),

        const SizedBox(height: 22),
        Row(
          children: [
            Text(
              'Son İşlem Gören Tüpler',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              '${controller.cylinders.length} kayıtlı tüp',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        ...recentCylinders.map((cylinder) {
          final gas = controller.findGasTypeByName(cylinder.gasType);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => showCylinderDetailSheet(
                  context: context,
                  controller: controller,
                  cylinderId: cylinder.id,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: (gas?.color ?? AppColors.primary)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.propane_tank_rounded,
                          color: gas?.color ?? AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cylinder.displayCode,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${cylinder.gasType} ${cylinder.volumeLiters}L • ${controller.describeCylinderLocation(cylinder)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                            Text(
                              '${cylinder.lastUpdatedByName ?? "-"} • ${DateFormatter.formatRelative(cylinder.lastTransactionAt)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      CylinderStatusBadge(
                        status: cylinder.status,
                        locationType: cylinder.locationType,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _QuickKpi extends StatelessWidget {
  const _QuickKpi({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkflowActionCard extends StatelessWidget {
  const _WorkflowActionCard({
    required this.operation,
    required this.onTap,
  });

  final HandheldOperation operation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shortTitle = switch (operation) {
      HandheldOperation.warehouseEntry => 'Depoya Giriş\n(Tüp Ekle)',
      HandheldOperation.customerDelivery => 'Müşteriye Teslim\n(Depodan Çıkış)',
      HandheldOperation.emptyReturn => 'Müşteriden\nBoş İade Al',
      HandheldOperation.refillComplete => 'Dolum Güncelle\n(Boş → Dolu)',
    };

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: operation.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      operation.icon,
                      color: operation.color,
                      size: 26,
                    ),
                  ),
                  Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 18,
                    color: operation.color.withValues(alpha: 0.7),
                  ),
                ],
              ),
              Text(
                shortTitle,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  height: 1.2,
                  color: operation.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
