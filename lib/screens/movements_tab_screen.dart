import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/qr_parser.dart';
import '../models/cylinder_transaction.dart';
import '../state/app_controller.dart';
import '../widgets/admin_sheets.dart';
import '../widgets/cylinder_detail_sheet.dart';

class MovementsTabScreen extends StatefulWidget {
  const MovementsTabScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<MovementsTabScreen> createState() => _MovementsTabScreenState();
}

class _MovementsTabScreenState extends State<MovementsTabScreen> {
  bool _onlyToday = false;
  TransactionActionType? _selectedAction;
  String? _selectedUserId;

  List<CylinderTransaction> get _filteredTransactions {
    return widget.controller.transactions.where((tx) {
      if (_onlyToday && !DateFormatter.isToday(tx.clientTimestamp)) {
        return false;
      }
      if (_selectedAction != null && tx.actionType != _selectedAction) {
        return false;
      }
      if (_selectedUserId != null && tx.userId != _selectedUserId) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final theme = Theme.of(context);
    final empStats = c.todayEmployeeStats;
    final list = _filteredTransactions;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // Employee Daily Counters Bar
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bar_chart_rounded, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Günlük İşlem Özeti (${c.todayTransactionCount} işlem)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => showEmployeeReportSheet(
                        context: context,
                        controller: c,
                      ),
                      icon: const Icon(Icons.assessment_rounded, size: 18),
                      label: const Text('Rapor'),
                    ),
                  ],
                ),
                if (empStats.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: empStats.map((stat) {
                        final selected = _selectedUserId == stat.userId;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            selected: selected,
                            label: Text(
                              '${stat.userName} (${stat.totalOperations})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                            onSelected: (_) {
                              setState(() {
                                _selectedUserId = selected ? null : stat.userId;
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Date & Action Filter Row
        Row(
          children: [
            ChoiceChip(
              label: const Text('Tümü'),
              selected: !_onlyToday,
              onSelected: (_) => setState(() => _onlyToday = false),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Bugün (${c.todayTransactionCount})'),
              selected: _onlyToday,
              onSelected: (_) => setState(() => _onlyToday = true),
            ),
            const Spacer(),
            if (_selectedAction != null || _selectedUserId != null)
              TextButton(
                onPressed: () => setState(() {
                  _selectedAction = null;
                  _selectedUserId = null;
                }),
                child: const Text('Filtreyi Temizle'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: TransactionActionType.values.map((action) {
              final selected = _selectedAction == action;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(action.shortLabel),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      _selectedAction = selected ? null : action;
                    });
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text('Kriterlere uygun hareket kaydı yok.')),
          )
        else
          ...list.map((tx) {
            final (Color color, IconData icon) = switch (tx.actionType) {
              TransactionActionType.customerDelivery => (
                  AppColors.statusCustomer,
                  Icons.local_shipping_rounded,
                ),
              TransactionActionType.customerDeliveryEmpty => (
                  AppColors.statusVehicle,
                  Icons.local_shipping_outlined,
                ),
              TransactionActionType.refillComplete => (
                  AppColors.statusFull,
                  Icons.local_gas_station_rounded,
                ),
              TransactionActionType.warehouseInFull => (
                  AppColors.statusFull,
                  Icons.inventory_rounded,
                ),
              TransactionActionType.warehouseInEmpty => (
                  AppColors.statusEmpty,
                  Icons.inventory_2_rounded,
                ),
              TransactionActionType.customerReturnVehicle => (
                  AppColors.statusVehicle,
                  Icons.assignment_return_rounded,
                ),
              TransactionActionType.customerReturnWarehouse => (
                  AppColors.statusEmpty,
                  Icons.warehouse_rounded,
                ),
              TransactionActionType.customerReturnFullVehicle ||
              TransactionActionType.customerReturnFullWarehouse => (
                  AppColors.statusFull,
                  Icons.assignment_returned_rounded,
                ),
              TransactionActionType.register => (
                  AppColors.primary,
                  Icons.add_box_rounded,
                ),
            };

            final displayCode = QrParser.extractDisplaySerial(tx.rawQrValue);

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => showCylinderDetailSheet(
                    context: context,
                    controller: c,
                    cylinderId: tx.cylinderId,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, color: color, size: 22),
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
                                        color: color,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  Tooltip(
                                    message: tx.isSynced
                                        ? 'Bulutla eşitlendi'
                                        : 'Çevrimdışı kuyrukta bekliyor',
                                    child: Icon(
                                      tx.isSynced
                                          ? Icons.cloud_done_rounded
                                          : Icons.cloud_upload_rounded,
                                      size: 16,
                                      color: tx.isSynced
                                          ? AppColors.online
                                          : AppColors.statusVehicle,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Tüp: $displayCode',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              if (tx.customerName != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Müşteri: ${tx.customerName}',
                                  style: const TextStyle(
                                    color: AppColors.statusCustomer,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                              if (tx.notes != null && tx.notes!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  tx.notes!,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                '${tx.userName} • ${DateFormatter.formatDateTime(tx.clientTimestamp)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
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
