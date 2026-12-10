import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/feedback_service.dart';
import '../models/customer.dart';
import '../models/cylinder.dart';
import '../state/app_controller.dart';
import '../widgets/manual_qr_entry_dialog.dart';
import '../widgets/quick_register_cylinder_sheet.dart';
import '../widgets/status_badge.dart';
import 'qr_scanner_screen.dart';

enum ExchangeBucket {
  fullGiven,
  emptyGiven,
  fullReceived,
  emptyReceived;

  String get title => switch (this) {
        ExchangeBucket.fullGiven => 'Dolu Verilen',
        ExchangeBucket.emptyGiven => 'Boş Verilen',
        ExchangeBucket.fullReceived => 'Dolu Alınan',
        ExchangeBucket.emptyReceived => 'Boş Alınan',
      };

  String get shortLabel => switch (this) {
        ExchangeBucket.fullGiven => 'Dolu Ver.',
        ExchangeBucket.emptyGiven => 'Boş Ver.',
        ExchangeBucket.fullReceived => 'Dolu Al.',
        ExchangeBucket.emptyReceived => 'Boş Al.',
      };

  String get subtitle => switch (this) {
        ExchangeBucket.fullGiven => 'Müşteriye dolu çıkış',
        ExchangeBucket.emptyGiven => 'Müşteriye boş çıkış',
        ExchangeBucket.fullReceived => 'Müşteriden dolu iade',
        ExchangeBucket.emptyReceived => 'Müşteriden boş iade',
      };

  IconData get icon => switch (this) {
        ExchangeBucket.fullGiven => Icons.north_east_rounded,
        ExchangeBucket.emptyGiven => Icons.call_made_rounded,
        ExchangeBucket.fullReceived => Icons.south_west_rounded,
        ExchangeBucket.emptyReceived => Icons.call_received_rounded,
      };

  Color get color => switch (this) {
        ExchangeBucket.fullGiven => AppColors.statusCustomer,
        ExchangeBucket.emptyGiven => AppColors.statusVehicle,
        ExchangeBucket.fullReceived => AppColors.statusFull,
        ExchangeBucket.emptyReceived => AppColors.statusEmpty,
      };
}

/// Full-screen customer delivery & exchange slip screen showing and letting
/// operators select: Dolu Verilen, Boş Verilen, Dolu Alınan, Boş Alınan.
class CustomerDeliveryExchangeScreen extends StatefulWidget {
  const CustomerDeliveryExchangeScreen({
    super.key,
    required this.controller,
    this.initialCustomer,
    this.initialCylinders = const [],
  });

  final AppController controller;
  final Customer? initialCustomer;
  final List<Cylinder> initialCylinders;

  @override
  State<CustomerDeliveryExchangeScreen> createState() =>
      _CustomerDeliveryExchangeScreenState();
}

class _CustomerDeliveryExchangeScreenState
    extends State<CustomerDeliveryExchangeScreen> {
  Customer? _selectedCustomer;
  ExchangeBucket _activeBucket = ExchangeBucket.fullGiven;
  bool _onlyEligible = true;
  bool _receiveToVehicle = true;
  bool _saving = false;
  String _search = '';

  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  final Map<ExchangeBucket, Set<String>> _selectedIds = {
    ExchangeBucket.fullGiven: <String>{},
    ExchangeBucket.emptyGiven: <String>{},
    ExchangeBucket.fullReceived: <String>{},
    ExchangeBucket.emptyReceived: <String>{},
  };

  @override
  void initState() {
    super.initState();
    _selectedCustomer = widget.initialCustomer;

    for (final cyl in widget.initialCylinders) {
      if (cyl.status == CylinderStatus.customerCustody) {
        _selectedIds[ExchangeBucket.emptyReceived]!.add(cyl.id);
        _selectedCustomer ??=
            widget.controller.findCustomerById(cyl.customerId);
      } else if (cyl.status == CylinderStatus.empty) {
        _selectedIds[ExchangeBucket.emptyGiven]!.add(cyl.id);
      } else {
        _selectedIds[ExchangeBucket.fullGiven]!.add(cyl.id);
      }
    }

    // If opened with pre-filled empties only, focus that bucket
    if (widget.initialCylinders.isNotEmpty &&
        _selectedIds[ExchangeBucket.fullGiven]!.isEmpty) {
      if (_selectedIds[ExchangeBucket.emptyGiven]!.isNotEmpty) {
        _activeBucket = ExchangeBucket.emptyGiven;
      } else if (_selectedIds[ExchangeBucket.emptyReceived]!.isNotEmpty) {
        _activeBucket = ExchangeBucket.emptyReceived;
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  int get _totalSelected =>
      _selectedIds.values.fold<int>(0, (sum, set) => sum + set.length);

  bool get _hasReceivedItems =>
      _selectedIds[ExchangeBucket.fullReceived]!.isNotEmpty ||
      _selectedIds[ExchangeBucket.emptyReceived]!.isNotEmpty;

  ExchangeBucket? _bucketHolding(String cylinderId) {
    for (final entry in _selectedIds.entries) {
      if (entry.value.contains(cylinderId)) return entry.key;
    }
    return null;
  }

  void _toggleCylinder(Cylinder cylinder) {
    setState(() {
      final activeSet = _selectedIds[_activeBucket]!;
      if (activeSet.contains(cylinder.id)) {
        activeSet.remove(cylinder.id);
      } else {
        // Ensure a cylinder belongs to only one bucket at a time
        for (final set in _selectedIds.values) {
          set.remove(cylinder.id);
        }
        activeSet.add(cylinder.id);
      }
    });
  }

  void _assignCylindersToActiveBucket(List<Cylinder> cylinders) {
    if (cylinders.isEmpty) return;
    setState(() {
      for (final cyl in cylinders) {
        for (final set in _selectedIds.values) {
          set.remove(cyl.id);
        }
        _selectedIds[_activeBucket]!.add(cyl.id);
      }
    });
  }

  List<Cylinder> _visibleCylinders() {
    final all = widget.controller.cylinders;
    final q = _search.trim().toLowerCase();

    final filtered = all.where((cyl) {
      final inActive = _selectedIds[_activeBucket]!.contains(cyl.id);

      if (_onlyEligible && !inActive) {
        final eligible = switch (_activeBucket) {
          ExchangeBucket.fullGiven =>
            cyl.status == CylinderStatus.full &&
                cyl.locationType != CylinderLocationType.customer,
          ExchangeBucket.emptyGiven =>
            cyl.status == CylinderStatus.empty &&
                cyl.locationType != CylinderLocationType.customer,
          ExchangeBucket.fullReceived || ExchangeBucket.emptyReceived =>
            _selectedCustomer != null
                ? (cyl.status == CylinderStatus.customerCustody &&
                    cyl.customerId == _selectedCustomer!.id)
                : cyl.status == CylinderStatus.customerCustody,
        };
        if (!eligible) return false;
      }

      if (q.isEmpty) return true;
      final loc = widget.controller.describeCylinderLocation(cyl).toLowerCase();
      return cyl.displayCode.toLowerCase().contains(q) ||
          cyl.rawQrValue.toLowerCase().contains(q) ||
          cyl.gasType.toLowerCase().contains(q) ||
          loc.contains(q);
    }).toList();

    // Show currently selected items in active bucket at the top
    filtered.sort((a, b) {
      final aSel = _selectedIds[_activeBucket]!.contains(a.id) ? 0 : 1;
      final bSel = _selectedIds[_activeBucket]!.contains(b.id) ? 0 : 1;
      if (aSel != bSel) return aSel.compareTo(bSel);
      return a.displayCode.compareTo(b.displayCode);
    });

    return filtered;
  }

  Future<void> _pickCustomer() async {
    final picked = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => _CustomerPickerModal(
        controller: widget.controller,
        selectedId: _selectedCustomer?.id,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedCustomer = picked);
    }
  }

  Future<void> _scanIntoActiveBucket() async {
    final scanned = await Navigator.of(context).push<List<Cylinder>>(
      MaterialPageRoute<List<Cylinder>>(
        builder: (_) => QrScannerScreen(
          controller: widget.controller,
          initialSerialMode: true,
          selectionModeTitle: '${_activeBucket.title} • QR Okut',
        ),
      ),
    );
    if (scanned != null && scanned.isNotEmpty && mounted) {
      _assignCylindersToActiveBucket(scanned);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${scanned.length} tüp "${_activeBucket.title}" listesine eklendi.',
          ),
          backgroundColor: _activeBucket.color,
        ),
      );
    }
  }

  Future<void> _manualAddIntoActiveBucket() async {
    final rawQr = await showManualQrEntrySheet(
      context: context,
      controller: widget.controller,
    );
    if (rawQr == null || !mounted) return;

    var cylinder = widget.controller.findCylinderByRawQr(rawQr);
    if (cylinder == null) {
      await FeedbackService.instance.playNewCylinder();
      if (!mounted) return;
      cylinder = await showQuickRegisterCylinderSheet(
        context: context,
        controller: widget.controller,
        rawQrValue: rawQr,
      );
      if (cylinder == null || !mounted) return;
    } else {
      await FeedbackService.instance.playScanSuccess();
    }

    _assignCylindersToActiveBucket([cylinder]);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${cylinder.displayCode} "${_activeBucket.title}" listesine eklendi.',
          ),
          backgroundColor: _activeBucket.color,
        ),
      );
    }
  }

  Future<void> _confirmExchange() async {
    final customer = _selectedCustomer;
    if (customer == null || _totalSelected == 0 || _saving) return;

    setState(() => _saving = true);
    try {
      List<Cylinder> resolve(ExchangeBucket b) => _selectedIds[b]!
          .map((id) => widget.controller.findCylinderById(id))
          .whereType<Cylinder>()
          .toList();

      final fullGiven = resolve(ExchangeBucket.fullGiven);
      final emptyGiven = resolve(ExchangeBucket.emptyGiven);
      final fullReceived = resolve(ExchangeBucket.fullReceived);
      final emptyReceived = resolve(ExchangeBucket.emptyReceived);

      await widget.controller.processCustomerExchange(
        customer: customer,
        fullGiven: fullGiven,
        emptyGiven: emptyGiven,
        fullReceived: fullReceived,
        emptyReceived: emptyReceived,
        receiveToVehicle: _receiveToVehicle,
        notes: _notesCtrl.text,
      );

      await FeedbackService.instance.playScanSuccess();

      if (mounted) {
        final parts = <String>[
          if (fullGiven.isNotEmpty) '${fullGiven.length} Dolu Verilen',
          if (emptyGiven.isNotEmpty) '${emptyGiven.length} Boş Verilen',
          if (fullReceived.isNotEmpty) '${fullReceived.length} Dolu Alınan',
          if (emptyReceived.isNotEmpty) '${emptyReceived.length} Boş Alınan',
        ];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${customer.name}: ${parts.join(", ")} kaydedildi.'),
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
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final customer = _selectedCustomer;
        final visible = _visibleCylinders();
        final user = widget.controller.currentUser;
        final vehicleLabel = user?.vehiclePlate?.isNotEmpty == true
            ? 'Aracıma (${user!.vehiclePlate})'
            : 'Aracıma';

        return Scaffold(
          appBar: AppBar(
            title: const Text('Müşteriye Teslim / Alım'),
            actions: [
              if (_totalSelected > 0)
                TextButton(
                  onPressed: () {
                    setState(() {
                      for (final s in _selectedIds.values) {
                        s.clear();
                      }
                    });
                  },
                  child: const Text(
                    'Temizle',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              // 1. Customer Selection Card + 4-Category Grid Header
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Column(
                  children: [
                    // Customer selector card
                    Material(
                      color: customer != null
                          ? AppColors.statusCustomerBg
                          : theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: _pickCustomer,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: customer != null
                                  ? AppColors.statusCustomer
                                  : AppColors.primary.withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.business_rounded,
                                color: customer != null
                                    ? AppColors.statusCustomer
                                    : AppColors.primary,
                                size: 26,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: customer == null
                                    ? const Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Müşteri Seçin *',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          Text(
                                            'Teslimat ve iade yapılacak firmayı seçmek için dokunun',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                        ],
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            customer.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 15,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          Text(
                                            '${customer.city ?? ""}${customer.city != null ? " • " : ""}${widget.controller.cylindersForCustomer(customer.id).length} aktif zimmetli tüp',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.statusCustomer,
                                            ),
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
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  customer == null ? 'Seç' : 'Değiştir',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 4 Categories 2x2 Selector Grid:
                    // Dolu Verilen | Boş Verilen
                    // Dolu Alınan  | Boş Alınan
                    Row(
                      children: [
                        Expanded(
                          child: _BucketCard(
                            bucket: ExchangeBucket.fullGiven,
                            count: _selectedIds[ExchangeBucket.fullGiven]!.length,
                            selected: _activeBucket == ExchangeBucket.fullGiven,
                            onTap: () => setState(
                              () => _activeBucket = ExchangeBucket.fullGiven,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BucketCard(
                            bucket: ExchangeBucket.emptyGiven,
                            count:
                                _selectedIds[ExchangeBucket.emptyGiven]!.length,
                            selected:
                                _activeBucket == ExchangeBucket.emptyGiven,
                            onTap: () => setState(
                              () => _activeBucket = ExchangeBucket.emptyGiven,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _BucketCard(
                            bucket: ExchangeBucket.fullReceived,
                            count: _selectedIds[ExchangeBucket.fullReceived]!
                                .length,
                            selected:
                                _activeBucket == ExchangeBucket.fullReceived,
                            onTap: () => setState(
                              () => _activeBucket = ExchangeBucket.fullReceived,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BucketCard(
                            bucket: ExchangeBucket.emptyReceived,
                            count: _selectedIds[ExchangeBucket.emptyReceived]!
                                .length,
                            selected:
                                _activeBucket == ExchangeBucket.emptyReceived,
                            onTap: () => setState(
                              () =>
                                  _activeBucket = ExchangeBucket.emptyReceived,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Search + QR Scan + Manual QR Row
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search_rounded),
                              hintText: '${_activeBucket.title} tüp ara...',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              suffixIcon: _search.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _search = '');
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (v) => setState(() => _search = v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: _scanIntoActiveBucket,
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                _activeBucket.color.withValues(alpha: 0.14),
                            foregroundColor: _activeBucket.color,
                            minimumSize: const Size(0, 46),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 20,
                          ),
                          label: const Text(
                            'QR Okut',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.outlined(
                          tooltip: 'Manuel QR Ekle',
                          onPressed: _manualAddIntoActiveBucket,
                          icon: const Icon(Icons.keyboard_rounded, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Filter Mode Bar
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_activeBucket.title} (${visible.length} tüp)',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: _activeBucket.color,
                            ),
                          ),
                        ),
                        FilterChip(
                          selected: !_onlyEligible,
                          label: Text(
                            _onlyEligible ? 'Tümünü Göster' : 'Tüm Tüpler Açık',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) =>
                              setState(() => _onlyEligible = !_onlyEligible),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 2. Scrollable Selectable Cylinder List
              Expanded(
                child: visible.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _activeBucket.icon,
                                size: 42,
                                color:
                                    _activeBucket.color.withValues(alpha: 0.5),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _emptyListHint(),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  if (_onlyEligible)
                                    OutlinedButton(
                                      onPressed: () =>
                                          setState(() => _onlyEligible = false),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 42),
                                      ),
                                      child: const Text('Tüm Tüpleri Göster'),
                                    ),
                                  FilledButton.tonalIcon(
                                    onPressed: _scanIntoActiveBucket,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 42),
                                    ),
                                    icon: const Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('QR ile Ekle'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, idx) {
                          final cyl = visible[idx];
                          final holderBucket = _bucketHolding(cyl.id);
                          final isCheckedInActive =
                              holderBucket == _activeBucket;
                          final isInOtherBucket =
                              holderBucket != null && !isCheckedInActive;
                          final gasObj =
                              widget.controller.findGasTypeByName(cyl.gasType);

                          return Material(
                            color: isCheckedInActive
                                ? _activeBucket.color.withValues(alpha: 0.1)
                                : Theme.of(ctx).cardTheme.color,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              onTap: () => _toggleCylinder(cyl),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isCheckedInActive
                                        ? _activeBucket.color
                                        : AppColors.cardBorderLight,
                                    width: isCheckedInActive ? 2 : 1.1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: isCheckedInActive,
                                      activeColor: _activeBucket.color,
                                      onChanged: (_) => _toggleCylinder(cyl),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  cyl.displayCode,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 14.5,
                                                  ),
                                                ),
                                              ),
                                              CylinderStatusBadge(
                                                status: cyl.status,
                                                locationType: cyl.locationType,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Row(
                                            children: [
                                              GasTypePill(
                                                gasType: cyl.gasType,
                                                volumeLiters: cyl.volumeLiters,
                                                color: gasObj?.color ??
                                                    AppColors.primary,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  widget.controller
                                                      .describeCylinderLocation(
                                                    cyl,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (isInOtherBucket) ...[
                                            const SizedBox(height: 5),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: holderBucket.color
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '${holderBucket.title} listesinde seçili (dokunursanız buraya taşınır)',
                                                style: TextStyle(
                                                  color: holderBucket.color,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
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
                        },
                      ),
              ),

              // 3. Sticky Bottom Confirmation & Summary Tray
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: AppColors.cardBorderLight.withValues(alpha: 0.9),
                      width: 1.2,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_hasReceivedItems) ...[
                          Row(
                            children: [
                              const Text(
                                'Alınanlar:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SegmentedButton<bool>(
                                  segments: [
                                    ButtonSegment(
                                      value: true,
                                      label: Text(
                                        vehicleLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      icon: const Icon(
                                        Icons.local_shipping_rounded,
                                        size: 16,
                                      ),
                                    ),
                                    const ButtonSegment(
                                      value: false,
                                      label: Text('Depoya'),
                                      icon: Icon(
                                        Icons.warehouse_rounded,
                                        size: 16,
                                      ),
                                    ),
                                  ],
                                  selected: {_receiveToVehicle},
                                  onSelectionChanged: (s) => setState(
                                    () => _receiveToVehicle = s.first,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (_totalSelected > 0) ...[
                          TextField(
                            controller: _notesCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Teslimat / İrsaliye notu (isteğe bağlı)',
                              prefixIcon: Icon(Icons.notes_rounded, size: 18),
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        // 4-count live summary strip
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: ExchangeBucket.values.map((b) {
                            final cnt = _selectedIds[b]!.length;
                            return Expanded(
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                decoration: BoxDecoration(
                                  color: cnt > 0
                                      ? b.color.withValues(alpha: 0.14)
                                      : Colors.grey.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${b.shortLabel}: $cnt',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: cnt > 0 ? b.color : Colors.grey,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed:
                              (customer == null || _totalSelected == 0 || _saving)
                                  ? null
                                  : _confirmExchange,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            minimumSize: const Size(double.infinity, 52),
                          ),
                          icon: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_circle_rounded),
                          label: Text(
                            _saving
                                ? 'Kaydediliyor...'
                                : customer == null
                                    ? 'Önce Müşteri Seçin'
                                    : _totalSelected == 0
                                        ? 'Verilen veya Alınan Tüp Seçin'
                                        : 'Teslim / Alımı Onayla ($_totalSelected Tüp)',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _emptyListHint() {
    switch (_activeBucket) {
      case ExchangeBucket.fullGiven:
        return 'Depo/araçta uygun dolu tüp bulunamadı. "Tüm Tüpleri Göster" veya "QR ile Ekle" kullanabilirsiniz.';
      case ExchangeBucket.emptyGiven:
        return 'Depo/araçta uygun boş tüp bulunamadı. "Tüm Tüpleri Göster" veya "QR ile Ekle" kullanabilirsiniz.';
      case ExchangeBucket.fullReceived:
      case ExchangeBucket.emptyReceived:
        if (_selectedCustomer != null) {
          return '"${_selectedCustomer!.name}" zimmetinde kayıtlı tüp görünmüyor. Başka bir tüp almak için "Tüm Tüpleri Göster" veya "QR ile Ekle" kullanın.';
        }
        return 'Müşteride zimmetli tüp bulunamadı.';
    }
  }
}

class _BucketCard extends StatelessWidget {
  const _BucketCard({
    required this.bucket,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final ExchangeBucket bucket;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? bucket.color.withValues(alpha: 0.16)
          : Theme.of(context).cardTheme.color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? bucket.color : AppColors.cardBorderLight,
              width: selected ? 2.2 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bucket.color.withValues(alpha: selected ? 1 : 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  bucket.icon,
                  size: 18,
                  color: selected ? Colors.white : bucket.color,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bucket.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: bucket.color,
                      ),
                    ),
                    Text(
                      bucket.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: count > 0
                      ? bucket.color
                      : Colors.grey.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: count > 0 ? Colors.white : Colors.grey.shade700,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerPickerModal extends StatefulWidget {
  const _CustomerPickerModal({
    required this.controller,
    this.selectedId,
  });

  final AppController controller;
  final String? selectedId;

  @override
  State<_CustomerPickerModal> createState() => _CustomerPickerModalState();
}

class _CustomerPickerModalState extends State<_CustomerPickerModal> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final customers = widget.controller.customers.where((c) {
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          (c.city?.toLowerCase().contains(q) ?? false) ||
          (c.contactPerson?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Müşteri Seçin',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 10),
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Firma adı, şehir veya yetkili ara...',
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
                        final c = customers[idx];
                        final selected = c.id == widget.selectedId;
                        final count = widget.controller
                            .cylindersForCustomer(c.id)
                            .length;
                        return Card(
                          color: selected ? AppColors.statusCustomerBg : null,
                          child: ListTile(
                            onTap: () => Navigator.of(ctx).pop(c),
                            leading: Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.business_rounded,
                              color: AppColors.statusCustomer,
                            ),
                            title: Text(
                              c.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              [
                                if (c.contactPerson != null) c.contactPerson!,
                                if (c.city != null) c.city!,
                              ].join(' • '),
                            ),
                            trailing: Chip(
                              label: Text('$count zimmet'),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
