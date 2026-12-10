import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../models/cylinder.dart';
import '../state/app_controller.dart';
import '../widgets/admin_sheets.dart';
import '../widgets/cylinder_detail_sheet.dart';
import '../widgets/status_badge.dart';

enum _StockFilter { all, warehouseFull, warehouseEmpty, customerCustody, vehicle }

class WarehouseTabScreen extends StatefulWidget {
  const WarehouseTabScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<WarehouseTabScreen> createState() => _WarehouseTabScreenState();
}

class _WarehouseTabScreenState extends State<WarehouseTabScreen> {
  _StockFilter _statusFilter = _StockFilter.all;
  String? _selectedGasType;
  String _searchQuery = '';

  List<Cylinder> get _filteredCylinders {
    final q = _searchQuery.trim().toLowerCase();
    return widget.controller.cylinders.where((c) {
      final matchesStatus = switch (_statusFilter) {
        _StockFilter.all => true,
        _StockFilter.warehouseFull =>
          c.locationType == CylinderLocationType.warehouse &&
              c.status == CylinderStatus.full,
        _StockFilter.warehouseEmpty =>
          c.locationType == CylinderLocationType.warehouse &&
              c.status == CylinderStatus.empty,
        _StockFilter.customerCustody =>
          c.status == CylinderStatus.customerCustody,
        _StockFilter.vehicle => c.locationType == CylinderLocationType.vehicle,
      };
      if (!matchesStatus) return false;

      if (_selectedGasType != null && c.gasType != _selectedGasType) {
        return false;
      }

      if (q.isEmpty) return true;
      final location =
          widget.controller.describeCylinderLocation(c).toLowerCase();
      return c.rawQrValue.toLowerCase().contains(q) ||
          c.displayCode.toLowerCase().contains(q) ||
          c.gasType.toLowerCase().contains(q) ||
          location.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final theme = Theme.of(context);
    final gasSummaries = c.gasStockSummaries;
    final empStats = c.todayEmployeeStats;
    final items = _filteredCylinders;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // Live Warehouse Summary Header Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.analytics_rounded,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Canlı Depo Özeti',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Toplam ${c.cylinders.length} tüp',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetric(
                        label: 'Depo Dolu',
                        value: c.warehouseFullCount,
                        color: AppColors.statusFull,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SummaryMetric(
                        label: 'Depo Boş',
                        value: c.warehouseEmptyCount,
                        color: AppColors.statusEmpty,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SummaryMetric(
                        label: 'Müşteride',
                        value: c.customerCustodyCount,
                        color: AppColors.statusCustomer,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SummaryMetric(
                        label: 'Araçlarda',
                        value: c.vehicleCylinderCount,
                        color: AppColors.statusVehicle,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Text(
                  'Gaz Cinsine Göre Stok',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                ...gasSummaries.map((summary) {
                  final gasObj = c.findGasTypeByName(summary.gasType);
                  final selected = _selectedGasType == summary.gasType;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        _selectedGasType =
                            selected ? null : summary.gasType;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary.withValues(alpha: 0.1)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? AppColors.primary
                              : AppColors.cardBorderLight.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: gasObj?.color ?? AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              summary.gasType,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          _CountTag(
                            label: 'D',
                            value: summary.warehouseFull,
                            color: AppColors.statusFull,
                          ),
                          const SizedBox(width: 6),
                          _CountTag(
                            label: 'B',
                            value: summary.warehouseEmpty,
                            color: AppColors.statusEmpty,
                          ),
                          const SizedBox(width: 6),
                          _CountTag(
                            label: 'Z',
                            value: summary.atCustomers,
                            color: AppColors.statusCustomer,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 4),
                Text(
                  'D: Depo Dolu • B: Depo Boş • Z: Müşteride Zimmetli (filtrelemek için gaz satırına dokunun)',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Employee Daily Operation Summary Strip
        if (empStats.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.groups_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Bugünkü Personel İşlemleri (${c.todayTransactionCount})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => showEmployeeReportSheet(
                          context: context,
                          controller: c,
                        ),
                        child: const Text('Detay'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: empStats.map((s) {
                      return Chip(
                        avatar: CircleAvatar(
                          backgroundColor: AppColors.primary,
                          child: Text(
                            s.userName.isNotEmpty ? s.userName[0] : '?',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        label: Text(
                          '${s.userName}: ${s.totalOperations}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        visualDensity: VisualDensity.compact,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ],

        // Admin Controls (Add Gas Type & Bulk CSV Import)
        if (c.isAdmin) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => showAddGasTypeSheet(
                    context: context,
                    controller: c,
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                  label: const Text('Gaz Türü Ekle'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => showCsvImportSheet(
                    context: context,
                    controller: c,
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.upload_file_rounded, size: 20),
                  label: const Text('CSV İçe Aktar'),
                ),
              ),
            ],
          ),
        ],

        const SizedBox(height: 14),
        // Search & Filter Bar
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'QR kod, seri no, gaz cinsi veya müşteri ara...',
            isDense: true,
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () => setState(() => _searchQuery = ''),
                  )
                : null,
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip('Tümü', _StockFilter.all),
              const SizedBox(width: 6),
              _filterChip('Depo Dolu', _StockFilter.warehouseFull),
              const SizedBox(width: 6),
              _filterChip('Depo Boş', _StockFilter.warehouseEmpty),
              const SizedBox(width: 6),
              _filterChip('Müşteride', _StockFilter.customerCustody),
              const SizedBox(width: 6),
              _filterChip('Araçta', _StockFilter.vehicle),
              if (_selectedGasType != null) ...[
                const SizedBox(width: 6),
                InputChip(
                  label: Text('Gaz: $_selectedGasType'),
                  onDeleted: () => setState(() => _selectedGasType = null),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text('Seçili filtrelerle eşleşen tüp bulunamadı.'),
            ),
          )
        else
          ...items.map((cylinder) {
            final gasObj = c.findGasTypeByName(cylinder.gasType);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => showCylinderDetailSheet(
                    context: context,
                    controller: c,
                    cylinderId: cylinder.id,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cylinder.displayCode,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                            CylinderStatusBadge(
                              status: cylinder.status,
                              locationType: cylinder.locationType,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            GasTypePill(
                              gasType: cylinder.gasType,
                              volumeLiters: cylinder.volumeLiters,
                              color: gasObj?.color ?? AppColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                c.describeCylinderLocation(cylinder),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Son işlem: ${cylinder.lastUpdatedByName ?? "-"} • ${DateFormatter.formatRelative(cylinder.lastTransactionAt)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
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

  Widget _filterChip(String label, _StockFilter filter) {
    return ChoiceChip(
      label: Text(label),
      selected: _statusFilter == filter,
      onSelected: (_) => setState(() => _statusFilter = filter),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountTag extends StatelessWidget {
  const _CountTag({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        '$label:$value',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}
