import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/feedback_service.dart';
import '../models/customer.dart';
import '../models/cylinder.dart';
import '../screens/customer_delivery_exchange_screen.dart';
import '../state/app_controller.dart';
import 'status_badge.dart';

enum HandheldOperation {
  warehouseEntry,
  customerDelivery,
  emptyReturn,
  refillComplete;

  String get title => switch (this) {
        HandheldOperation.warehouseEntry => 'Depoya Giriş (Tüp Ekle)',
        HandheldOperation.customerDelivery => 'Müşteriye Teslim (Çıkış)',
        HandheldOperation.emptyReturn => 'Müşteriden Boş İade Al',
        HandheldOperation.refillComplete => 'Dolum Güncelle (Boş → Dolu)',
      };

  String get subtitle => switch (this) {
        HandheldOperation.warehouseEntry =>
          'Sahadan veya dolumdan gelen tüpleri Dolu/Boş olarak stoğa ekle',
        HandheldOperation.customerDelivery =>
          'Müşteri seçerek dolu tüpleri zimmete geçir ve depodan düş',
        HandheldOperation.emptyReturn =>
          'Müşteri zimmetinden düşüp boş olarak araca veya depoya al',
        HandheldOperation.refillComplete =>
          'Depoda doldurulan boş tüpleri Dolu durumuna geçir',
      };

  IconData get icon => switch (this) {
        HandheldOperation.warehouseEntry => Icons.inventory_rounded,
        HandheldOperation.customerDelivery => Icons.local_shipping_rounded,
        HandheldOperation.emptyReturn => Icons.assignment_return_rounded,
        HandheldOperation.refillComplete => Icons.local_gas_station_rounded,
      };

  Color get color => switch (this) {
        HandheldOperation.warehouseEntry => AppColors.primary,
        HandheldOperation.customerDelivery => AppColors.statusCustomer,
        HandheldOperation.emptyReturn => AppColors.statusEmpty,
        HandheldOperation.refillComplete => AppColors.statusFull,
      };
}

/// Lets the operator pick which of the 4 handheld operations to apply
/// to one or more scanned cylinders.
Future<bool> showOperationPickerAndExecute({
  required BuildContext context,
  required AppController controller,
  required List<Cylinder> targets,
}) async {
  final selectedOp = await showModalBottomSheet<HandheldOperation>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'İşlem Seçin (${targets.length} Tüp)',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              targets.length == 1
                  ? '${targets.first.displayCode} • ${targets.first.gasType} ${targets.first.volumeLiters}L'
                  : 'Seçilen ${targets.length} tüp için toplu işlem uygulanacak',
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            ...HandheldOperation.values.map(
              (op) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _OperationTileButton(
                  operation: op,
                  onTap: () => Navigator.of(ctx).pop(op),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  if (selectedOp == null || !context.mounted) return false;
  return executeHandheldOperation(
    context: context,
    controller: controller,
    operation: selectedOp,
    targets: targets,
  );
}

Future<bool> executeHandheldOperation({
  required BuildContext context,
  required AppController controller,
  required HandheldOperation operation,
  required List<Cylinder> targets,
}) async {
  if (targets.isEmpty) return false;

  switch (operation) {
    case HandheldOperation.warehouseEntry:
      return showWarehouseEntrySheet(
        context: context,
        controller: controller,
        targets: targets,
      );
    case HandheldOperation.customerDelivery:
      final res = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => CustomerDeliveryExchangeScreen(
            controller: controller,
            initialCylinders: targets,
          ),
        ),
      );
      return res == true;
    case HandheldOperation.emptyReturn:
      return showEmptyReturnSheet(
        context: context,
        controller: controller,
        targets: targets,
      );
    case HandheldOperation.refillComplete:
      return showRefillCompleteSheet(
        context: context,
        controller: controller,
        targets: targets,
      );
  }
}

class _OperationTileButton extends StatelessWidget {
  const _OperationTileButton({
    required this.operation,
    required this.onTap,
  });

  final HandheldOperation operation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: operation.color.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: operation.color.withValues(alpha: 0.35),
              width: 1.3,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: operation.color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(operation.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      operation.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: operation.color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      operation.subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: operation.color),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 1. DEPOYA GİRİŞ (DOLU / BOŞ)
// =============================================================================
Future<bool> showWarehouseEntrySheet({
  required BuildContext context,
  required AppController controller,
  required List<Cylinder> targets,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _WarehouseEntrySheet(
      controller: controller,
      targets: targets,
    ),
  );
  return result == true;
}

class _WarehouseEntrySheet extends StatefulWidget {
  const _WarehouseEntrySheet({
    required this.controller,
    required this.targets,
  });

  final AppController controller;
  final List<Cylinder> targets;

  @override
  State<_WarehouseEntrySheet> createState() => _WarehouseEntrySheetState();
}

class _WarehouseEntrySheetState extends State<_WarehouseEntrySheet> {
  bool _isFull = true;
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await widget.controller.warehouseEntry(
        targets: widget.targets,
        isFull: _isFull,
        notes: _notesCtrl.text,
      );
      await FeedbackService.instance.playScanSuccess();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.targets.length} tüp depoya ${_isFull ? "DOLU" : "BOŞ"} olarak eklendi.',
            ),
            backgroundColor: AppColors.statusFull,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Depoya Giriş (${widget.targets.length} Tüp)',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Depoya alınan tüplerin doluluk durumunu seçin:',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _ChoiceCard(
                  title: 'DOLU',
                  subtitle: 'Satışa / teslime hazır',
                  icon: Icons.check_circle_rounded,
                  color: AppColors.statusFull,
                  selected: _isFull,
                  onTap: () => setState(() => _isFull = true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ChoiceCard(
                  title: 'BOŞ',
                  subtitle: 'Dolum bekleyen stok',
                  icon: Icons.battery_alert_rounded,
                  color: AppColors.statusEmpty,
                  selected: !_isFull,
                  onTap: () => setState(() => _isFull = false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'İşlem Notu (İsteğe Bağlı)',
              hintText: 'Örn: Dolum tesisinden geldi / Araçtan boşaltıldı',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor:
                  _isFull ? AppColors.statusFull : AppColors.statusEmpty,
            ),
            icon: const Icon(Icons.inventory_rounded),
            label: Text(
              _saving
                  ? 'İşleniyor...'
                  : 'Depoya ${_isFull ? "DOLU" : "BOŞ"} Ekle (${widget.targets.length})',
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 2. MÜŞTERİYE TESLİM / DEPODAN ÇIKIŞ
// =============================================================================
Future<bool> showCustomerDeliverySheet({
  required BuildContext context,
  required AppController controller,
  required List<Cylinder> targets,
  Customer? preselectedCustomer,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _CustomerDeliverySheet(
      controller: controller,
      targets: targets,
      preselectedCustomer: preselectedCustomer,
    ),
  );
  return result == true;
}

class _CustomerDeliverySheet extends StatefulWidget {
  const _CustomerDeliverySheet({
    required this.controller,
    required this.targets,
    this.preselectedCustomer,
  });

  final AppController controller;
  final List<Cylinder> targets;
  final Customer? preselectedCustomer;

  @override
  State<_CustomerDeliverySheet> createState() => _CustomerDeliverySheetState();
}

class _CustomerDeliverySheetState extends State<_CustomerDeliverySheet> {
  Customer? _selectedCustomer;
  String _search = '';
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedCustomer = widget.preselectedCustomer;
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final customer = _selectedCustomer;
    if (customer == null) return;
    setState(() => _saving = true);
    try {
      await widget.controller.deliverToCustomer(
        targets: widget.targets,
        customer: customer,
        notes: _notesCtrl.text,
      );
      await FeedbackService.instance.playScanSuccess();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.targets.length} tüp "${customer.name}" zimmetine teslim edildi.',
            ),
            backgroundColor: AppColors.statusCustomer,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = widget.controller.customers.where((c) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return c.name.toLowerCase().contains(q) ||
          (c.city?.toLowerCase().contains(q) ?? false) ||
          (c.contactPerson?.toLowerCase().contains(q) ?? false);
    }).toList();

    final nonFullCount = widget.targets
        .where((c) => c.status != CylinderStatus.full)
        .length;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Müşteriye Teslim (${widget.targets.length} Tüp)',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            if (nonFullCount > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.statusVehicleBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.statusVehicle.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.statusVehicle,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Uyarı: Seçilen $nonFullCount tüp sistemde "Dolu" görünmüyor. Onaylarsanız yine de müşteriye zimmetlenecektir.',
                        style: const TextStyle(
                          color: AppColors.statusVehicle,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Müşteri ara (firma adı, şehir, yetkili)...',
                isDense: true,
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: customers.isEmpty
                  ? const Center(child: Text('Eşleşen müşteri bulunamadı.'))
                  : ListView.separated(
                      itemCount: customers.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final customer = customers[idx];
                        final selected = _selectedCustomer?.id == customer.id;
                        final activeCount = widget.controller
                            .cylindersForCustomer(customer.id)
                            .length;
                        return Material(
                          color: selected
                              ? AppColors.statusCustomerBg
                              : Theme.of(ctx).cardTheme.color,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () =>
                                setState(() => _selectedCustomer = customer),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.statusCustomer
                                      : AppColors.cardBorderLight,
                                  width: selected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: selected
                                        ? AppColors.statusCustomer
                                        : Colors.grey,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          customer.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        if (customer.city != null ||
                                            customer.contactPerson != null)
                                          Text(
                                            [
                                              if (customer.contactPerson != null)
                                                customer.contactPerson!,
                                              if (customer.city != null)
                                                customer.city!,
                                            ].join(' • '),
                                            style: Theme.of(ctx)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                      ],
                                    ),
                                  ),
                                  Chip(
                                    label: Text('$activeCount zimmet'),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Teslimat Notu (İsteğe Bağlı)',
                hintText: 'Örn: İrsaliye #4521, kapıda teslim',
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed:
                  (_selectedCustomer == null || _saving) ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.statusCustomer,
              ),
              icon: const Icon(Icons.local_shipping_rounded),
              label: Text(
                _saving
                    ? 'Teslim Ediliyor...'
                    : _selectedCustomer == null
                        ? 'Önce Müşteri Seçin'
                        : 'Teslimatı Onayla (${widget.targets.length} Tüp)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 3. MÜŞTERİDEN BOŞ İADE ALMA (ARACA VEYA DEPOYA)
// =============================================================================
Future<bool> showEmptyReturnSheet({
  required BuildContext context,
  required AppController controller,
  required List<Cylinder> targets,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _EmptyReturnSheet(
      controller: controller,
      targets: targets,
    ),
  );
  return result == true;
}

class _EmptyReturnSheet extends StatefulWidget {
  const _EmptyReturnSheet({
    required this.controller,
    required this.targets,
  });

  final AppController controller;
  final List<Cylinder> targets;

  @override
  State<_EmptyReturnSheet> createState() => _EmptyReturnSheetState();
}

class _EmptyReturnSheetState extends State<_EmptyReturnSheet> {
  bool _toVehicle = true;
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await widget.controller.returnEmptyFromCustomer(
        targets: widget.targets,
        toVehicle: _toVehicle,
        notes: _notesCtrl.text,
      );
      await FeedbackService.instance.playScanSuccess();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.targets.length} boş tüp zimmetten düşülüp ${_toVehicle ? "aracınıza" : "depoya"} aktarıldı.',
            ),
            backgroundColor: AppColors.statusEmpty,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.currentUser;
    final vehicleLabel = user?.vehiclePlate?.isNotEmpty == true
        ? 'Aracıma (${user!.vehiclePlate})'
        : 'Aracıma Al';

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Müşteriden Boş İade (${widget.targets.length} Tüp)',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              const CylinderStatusBadge(status: CylinderStatus.empty),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Tüpler otomatik BOŞ yapılır ve müşteri zimmetinden düşülür. Nereye aktaralım?',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _ChoiceCard(
                  title: vehicleLabel,
                  subtitle: 'Sahada araca yüklendi',
                  icon: Icons.local_shipping_rounded,
                  color: AppColors.statusVehicle,
                  selected: _toVehicle,
                  onTap: () => setState(() => _toVehicle = true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ChoiceCard(
                  title: 'Doğrudan Depo',
                  subtitle: 'Ana depo boş stoğuna',
                  icon: Icons.warehouse_rounded,
                  color: AppColors.primary,
                  selected: !_toVehicle,
                  onTap: () => setState(() => _toVehicle = false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'İade Notu (İsteğe Bağlı)',
              hintText: 'Örn: Vana sağlam, kapak teslim alındı',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusEmpty,
            ),
            icon: const Icon(Icons.assignment_return_rounded),
            label: Text(
              _saving
                  ? 'Kaydediliyor...'
                  : 'Boş İadeyi Tamamla (${widget.targets.length} Tüp)',
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 4. DOLUM GÜNCELLEME (BOŞ -> DOLU)
// =============================================================================
Future<bool> showRefillCompleteSheet({
  required BuildContext context,
  required AppController controller,
  required List<Cylinder> targets,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _RefillCompleteSheet(
      controller: controller,
      targets: targets,
    ),
  );
  return result == true;
}

class _RefillCompleteSheet extends StatefulWidget {
  const _RefillCompleteSheet({
    required this.controller,
    required this.targets,
  });

  final AppController controller;
  final List<Cylinder> targets;

  @override
  State<_RefillCompleteSheet> createState() => _RefillCompleteSheetState();
}

class _RefillCompleteSheetState extends State<_RefillCompleteSheet> {
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await widget.controller.markRefillComplete(
        targets: widget.targets,
        notes: _notesCtrl.text,
      );
      await FeedbackService.instance.playScanSuccess();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.targets.length} tüp dolumu tamamlandı (Boş → Dolu).',
            ),
            backgroundColor: AppColors.statusFull,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dolum Güncelle (${widget.targets.length} Tüp)',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.statusFullBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.statusFull.withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CylinderStatusBadge(status: CylinderStatus.empty),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.statusFull,
                    size: 26,
                  ),
                ),
                CylinderStatusBadge(status: CylinderStatus.full),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Dolum Notu (İsteğe Bağlı)',
              hintText: 'Örn: Dolum rampası #2, 200 bar basınç testi OK',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusFull,
            ),
            icon: const Icon(Icons.local_gas_station_rounded),
            label: Text(
              _saving
                  ? 'Güncelleniyor...'
                  : 'Dolu Olarak İşaretle (${widget.targets.length} Tüp)',
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color.withValues(alpha: 0.14) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : AppColors.cardBorderLight,
              width: selected ? 2.2 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
