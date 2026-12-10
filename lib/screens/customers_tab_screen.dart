import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../models/customer.dart';
import '../state/app_controller.dart';
import '../widgets/admin_sheets.dart';
import '../widgets/cylinder_detail_sheet.dart';
import '../widgets/operation_sheets.dart';
import '../widgets/status_badge.dart';
import 'customer_delivery_exchange_screen.dart';

class CustomersTabScreen extends StatefulWidget {
  const CustomersTabScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<CustomersTabScreen> createState() => _CustomersTabScreenState();
}

class _CustomersTabScreenState extends State<CustomersTabScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final theme = Theme.of(context);
    final q = _search.trim().toLowerCase();

    final filtered = c.customers.where((customer) {
      if (q.isEmpty) return true;
      return customer.name.toLowerCase().contains(q) ||
          (customer.city?.toLowerCase().contains(q) ?? false) ||
          (customer.contactPerson?.toLowerCase().contains(q) ?? false) ||
          (customer.phone?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: c.isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => showAddCustomerSheet(
                context: context,
                controller: c,
              ),
              icon: const Icon(Icons.add_business_rounded),
              label: const Text('Yeni Müşteri'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
        children: [
          // Custody Header Banner
          Card(
            color: AppColors.statusCustomerBg,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.statusCustomer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.business_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c.customers.length} Kayıtlı Müşteri',
                          style: const TextStyle(
                            color: AppColors.statusCustomer,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Toplam ${c.customerCustodyCount} gaz tüpü müşterilerde zimmetli',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Müşteri ara (firma adı, şehir, yetkili)...',
              isDense: true,
              suffixIcon: _search.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => setState(() => _search = ''),
                    )
                  : null,
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 12),

          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: Text('Müşteri bulunamadı.')),
            )
          else
            ...filtered.map((customer) {
              final held = c.cylindersForCustomer(customer.id);
              final gasCounts = <String, int>{};
              for (final cyl in held) {
                gasCounts[cyl.gasType] = (gasCounts[cyl.gasType] ?? 0) + 1;
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openCustomerDetail(context, customer),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      customer.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      [
                                        if (customer.contactPerson != null)
                                          customer.contactPerson!,
                                        if (customer.city != null)
                                          customer.city!,
                                        if (customer.phone != null)
                                          customer.phone!,
                                      ].join(' • '),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: held.isEmpty
                                      ? Colors.grey.withValues(alpha: 0.14)
                                      : AppColors.statusCustomerBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${held.length} Zimmet',
                                  style: TextStyle(
                                    color: held.isEmpty
                                        ? Colors.grey.shade700
                                        : AppColors.statusCustomer,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (gasCounts.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: gasCounts.entries.map((entry) {
                                final gas = c.findGasTypeByName(entry.key);
                                final color = gas?.color ?? AppColors.primary;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${entry.value}× ${entry.key}',
                                    style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  void _openCustomerDetail(BuildContext context, Customer customer) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final held = widget.controller.cylindersForCustomer(customer.id);
            return DraggableScrollableSheet(
              initialChildSize: 0.8,
              minChildSize: 0.5,
              maxChildSize: 0.94,
              expand: false,
              builder: (sheetCtx, scrollCtrl) {
                return ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                  children: [
                    Text(
                      customer.name,
                      style: Theme.of(sheetCtx)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    if (customer.address != null)
                      Text(
                        '${customer.address}${customer.city != null ? " / ${customer.city}" : ""}',
                        style: Theme.of(sheetCtx).textTheme.bodyMedium,
                      ),
                    if (customer.phone != null ||
                        customer.contactPerson != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          [
                            if (customer.contactPerson != null)
                              'Yetkili: ${customer.contactPerson}',
                            if (customer.phone != null) customer.phone!,
                          ].join(' • '),
                          style: Theme.of(sheetCtx).textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 16),

                    // Quick Customer Actions
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CustomerDeliveryExchangeScreen(
                                    controller: widget.controller,
                                    initialCustomer: customer,
                                  ),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.statusCustomer,
                              minimumSize: const Size(0, 50),
                            ),
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            label: const Text('Tüp Teslim Et'),
                          ),
                        ),
                        if (held.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => showEmptyReturnSheet(
                                context: sheetCtx,
                                controller: widget.controller,
                                targets: held,
                              ),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 50),
                              ),
                              icon: const Icon(Icons.assignment_return_rounded),
                              label: Text('Tümünü İade Al (${held.length})'),
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 20),
                    Text(
                      'Müşteri Zimmetindeki Tüpler (${held.length})',
                      style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 10),
                    if (held.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'Bu müşteride aktif zimmetli tüp bulunmuyor.',
                          ),
                        ),
                      )
                    else
                      ...held.map((cyl) {
                        final gas =
                            widget.controller.findGasTypeByName(cyl.gasType);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                            child: ListTile(
                              onTap: () => showCylinderDetailSheet(
                                context: sheetCtx,
                                controller: widget.controller,
                                cylinderId: cyl.id,
                              ),
                              title: Text(
                                cyl.displayCode,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GasTypePill(
                                      gasType: cyl.gasType,
                                      volumeLiters: cyl.volumeLiters,
                                      color: gas?.color ?? AppColors.primary,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Teslim: ${cyl.lastUpdatedByName ?? "-"} • ${DateFormatter.formatDateTime(cyl.lastTransactionAt)}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: 'Boş İade Al',
                                icon: const Icon(
                                  Icons.assignment_return_rounded,
                                  color: AppColors.statusEmpty,
                                ),
                                onPressed: () => showEmptyReturnSheet(
                                  context: sheetCtx,
                                  controller: widget.controller,
                                  targets: [cyl],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
