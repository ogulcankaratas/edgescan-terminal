import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/feedback_service.dart';
import '../core/utils/qr_parser.dart';
import '../models/cylinder.dart';
import '../state/app_controller.dart';

/// Opens immediately when an unregistered QR code is scanned ("Yeni Tüp Tanımla").
/// Returns the newly registered [Cylinder] or null if cancelled.
Future<Cylinder?> showQuickRegisterCylinderSheet({
  required BuildContext context,
  required AppController controller,
  required String rawQrValue,
}) {
  return showModalBottomSheet<Cylinder>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _QuickRegisterCylinderSheet(
      controller: controller,
      rawQrValue: rawQrValue,
    ),
  );
}

class _QuickRegisterCylinderSheet extends StatefulWidget {
  const _QuickRegisterCylinderSheet({
    required this.controller,
    required this.rawQrValue,
  });

  final AppController controller;
  final String rawQrValue;

  @override
  State<_QuickRegisterCylinderSheet> createState() =>
      _QuickRegisterCylinderSheetState();
}

class _QuickRegisterCylinderSheetState
    extends State<_QuickRegisterCylinderSheet> {
  late String _selectedGasType;
  late int _selectedVolume;
  CylinderStatus _initialStatus = CylinderStatus.empty;
  final _customVolumeCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final gases = widget.controller.gasTypes;
    _selectedGasType = gases.isNotEmpty ? gases.first.name : 'Oksijen';
    final initialVolumes = gases.isNotEmpty
        ? gases.first.defaultVolumes
        : AppConstants.defaultVolumes;
    _selectedVolume = initialVolumes.contains(50)
        ? 50
        : (initialVolumes.isNotEmpty ? initialVolumes.first : 50);
  }

  @override
  void dispose() {
    _customVolumeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  List<int> get _volumeOptions {
    final gas = widget.controller.findGasTypeByName(_selectedGasType);
    final set = <int>{
      ...?gas?.defaultVolumes,
      10,
      40,
      50,
    };
    final list = set.toList()..sort();
    return list;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final customVol = int.tryParse(_customVolumeCtrl.text.trim());
    final finalVolume =
        (customVol != null && customVol > 0) ? customVol : _selectedVolume;

    try {
      final cylinder = await widget.controller.registerNewCylinder(
        rawQrValue: widget.rawQrValue,
        gasType: _selectedGasType,
        volumeLiters: finalVolume,
        initialStatus: _initialStatus,
        notes: _notesCtrl.text,
      );
      await FeedbackService.instance.playScanSuccess();
      if (mounted) {
        Navigator.of(context).pop(cylinder);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kayıt hatası: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gases = widget.controller.gasTypes;
    final displaySerial = QrParser.extractDisplaySerial(widget.rawQrValue);
    final isUrl = QrParser.isUrl(widget.rawQrValue);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_box_rounded,
                    color: AppColors.accent,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Yeni Tüp Tanımla',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Kayıtsız QR okutuldu — saniyeler içinde sisteme ekleyin',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Raw QR Preview Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isUrl ? Icons.link_rounded : Icons.qr_code_2_rounded,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isUrl ? 'URL Formatlı Mevcut QR' : 'Ham QR Kodu',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Seri: $displaySerial',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    widget.rawQrValue,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),
            Text(
              '1. Gaz Cinsi Seçin',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: gases.map((gas) {
                final selected = gas.name == _selectedGasType;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: gas.color,
                  backgroundColor: gas.color.withValues(alpha: 0.08),
                  side: BorderSide(
                    color: selected
                        ? gas.color
                        : gas.color.withValues(alpha: 0.35),
                    width: selected ? 2 : 1,
                  ),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Text(
                      '${gas.name} (${gas.code})',
                      style: TextStyle(
                        color: selected ? Colors.white : gas.color,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  onSelected: (_) {
                    setState(() {
                      _selectedGasType = gas.name;
                      if (!gas.defaultVolumes.contains(_selectedVolume) &&
                          gas.defaultVolumes.isNotEmpty) {
                        _selectedVolume = gas.defaultVolumes.last;
                      }
                    });
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 18),
            Text(
              '2. Tüp Hacmi (Litre)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _volumeOptions.map((vol) {
                final selected =
                    _selectedVolume == vol && _customVolumeCtrl.text.isEmpty;
                return ChoiceChip(
                  selected: selected,
                  label: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      '${vol}L',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  onSelected: (_) {
                    setState(() {
                      _selectedVolume = vol;
                      _customVolumeCtrl.clear();
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customVolumeCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Diğer Hacim (L)',
                      hintText: 'Örn: 20',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: SegmentedButton<CylinderStatus>(
                    segments: const [
                      ButtonSegment(
                        value: CylinderStatus.empty,
                        label: Text('Boş'),
                        icon: Icon(Icons.battery_alert_rounded, size: 18),
                      ),
                      ButtonSegment(
                        value: CylinderStatus.full,
                        label: Text('Dolu'),
                        icon: Icon(Icons.check_circle_rounded, size: 18),
                      ),
                    ],
                    selected: {_initialStatus},
                    onSelectionChanged: (s) =>
                        setState(() => _initialStatus = s.first),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Not (İsteğe Bağlı)',
                hintText: 'Örn: Yeni parti tüp, test tarihi 2026',
                isDense: true,
              ),
            ),
            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_isSaving ? 'Kaydediliyor...' : 'Tüpü Sisteme Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}
