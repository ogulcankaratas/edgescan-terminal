import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/feedback_service.dart';
import '../core/utils/qr_parser.dart';
import '../models/customer.dart';
import '../models/cylinder.dart';
import '../state/app_controller.dart';
import '../widgets/cylinder_detail_sheet.dart';
import '../widgets/manual_qr_entry_dialog.dart';
import '../widgets/operation_sheets.dart';
import '../widgets/quick_register_cylinder_sheet.dart';
import '../widgets/status_badge.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({
    super.key,
    required this.controller,
    this.initialSerialMode = false,
    this.presetOperation,
    this.presetCustomer,
    this.selectionModeTitle,
  });

  final AppController controller;
  final bool initialSerialMode;
  final HandheldOperation? presetOperation;
  final Customer? presetCustomer;

  /// When non-null, scanner acts as a picker returning `List<Cylinder>`
  /// to the caller (e.g. CustomerDeliveryExchangeScreen) without executing
  /// an operation immediately.
  final String? selectionModeTitle;

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final MobileScannerController _scannerController;
  late bool _serialMode;

  /// Tracks per-QR last scan timestamp for the 2-second debounce guard.
  final Map<String, DateTime> _lastScanTimes = {};
  final List<Cylinder> _batchCylinders = [];

  bool _isHandlingModal = false;
  bool _flashSuccessFrame = false;
  String? _bannerText;
  Color _bannerColor = AppColors.statusFull;
  Timer? _bannerTimer;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _serialMode = widget.initialSerialMode;
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 120,
      facing: CameraFacing.back,
      torchEnabled: false,
      formats: const [BarcodeFormat.qrCode, BarcodeFormat.all],
    );
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _flashTimer?.cancel();
    _scannerController.dispose();
    super.dispose();
  }

  void _showStatusPill(String message, Color color) {
    _bannerTimer?.cancel();
    setState(() {
      _bannerText = message;
      _bannerColor = color;
    });
    _bannerTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _bannerText = null);
    });
  }

  void _triggerFrameFlash() {
    _flashTimer?.cancel();
    setState(() => _flashSuccessFrame = true);
    _flashTimer = Timer(const Duration(milliseconds: 280), () {
      if (mounted) setState(() => _flashSuccessFrame = false);
    });
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isHandlingModal) return;

    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.trim().isEmpty) continue;
      await _processRawQr(raw);
      break;
    }
  }

  Future<void> _processRawQr(String rawInput, {bool bypassDebounce = false}) async {
    final normalized = QrParser.normalizeRaw(rawInput);
    if (normalized.isEmpty) return;

    final now = DateTime.now();
    if (!bypassDebounce) {
      final prev = _lastScanTimes[normalized];
      if (prev != null &&
          now.difference(prev) < AppConstants.serialScanDebounce) {
        return; // 2-second debounce guard prevents duplicate consecutive reads
      }
    }
    _lastScanTimes[normalized] = now;

    var cylinder = widget.controller.findCylinderByRawQr(normalized);

    if (cylinder == null) {
      // Unregistered QR -> instantly open "Yeni Tüp Tanımla" bottom sheet
      await FeedbackService.instance.playNewCylinder();
      _isHandlingModal = true;
      try {
        if (!mounted) return;
        cylinder = await showQuickRegisterCylinderSheet(
          context: context,
          controller: widget.controller,
          rawQrValue: normalized,
        );
      } finally {
        _isHandlingModal = false;
      }

      if (cylinder == null || !mounted) return;
      _lastScanTimes[normalized] = DateTime.now();
    } else {
      await FeedbackService.instance.playScanSuccess();
    }

    _triggerFrameFlash();

    if (_serialMode) {
      final alreadyAdded = _batchCylinders.any((c) => c.id == cylinder!.id);
      if (alreadyAdded) {
        await FeedbackService.instance.playWarning();
        _showStatusPill(
          'Zaten listede: ${cylinder.displayCode}',
          AppColors.statusVehicle,
        );
        return;
      }

      setState(() {
        _batchCylinders.insert(0, cylinder!);
      });
      _showStatusPill(
        '+1 Eklendi: ${cylinder.displayCode} (${cylinder.gasType} ${cylinder.volumeLiters}L)',
        AppColors.statusFull,
      );
      return;
    }

    // Single Scan Mode
    if (widget.selectionModeTitle != null) {
      if (mounted) {
        Navigator.of(context).pop<List<Cylinder>>([cylinder]);
      }
      return;
    }

    _isHandlingModal = true;
    try {
      if (!mounted) return;
      if (widget.presetOperation != null) {
        if (widget.presetOperation == HandheldOperation.customerDelivery &&
            widget.presetCustomer != null) {
          await showCustomerDeliverySheet(
            context: context,
            controller: widget.controller,
            targets: [cylinder],
            preselectedCustomer: widget.presetCustomer,
          );
        } else {
          await executeHandheldOperation(
            context: context,
            controller: widget.controller,
            operation: widget.presetOperation!,
            targets: [cylinder],
          );
        }
      } else {
        await showCylinderDetailSheet(
          context: context,
          controller: widget.controller,
          cylinderId: cylinder.id,
        );
      }
    } finally {
      _isHandlingModal = false;
      _lastScanTimes[normalized] = DateTime.now();
    }
  }

  Future<void> _openManualEntry() async {
    _isHandlingModal = true;
    String? manualQr;
    try {
      manualQr = await showManualQrEntrySheet(
        context: context,
        controller: widget.controller,
      );
    } finally {
      _isHandlingModal = false;
    }

    if (manualQr != null && mounted) {
      await _processRawQr(manualQr, bypassDebounce: true);
    }
  }

  Future<void> _executeBatch() async {
    if (_batchCylinders.isEmpty) return;

    if (widget.selectionModeTitle != null) {
      final latestTargets = _batchCylinders
          .map((c) => widget.controller.findCylinderById(c.id) ?? c)
          .toList();
      if (mounted) {
        Navigator.of(context).pop<List<Cylinder>>(latestTargets);
      }
      return;
    }

    _isHandlingModal = true;
    bool completed = false;
    try {
      // Refresh cylinder references from controller before executing
      final latestTargets = _batchCylinders
          .map((c) => widget.controller.findCylinderById(c.id) ?? c)
          .toList();

      if (widget.presetOperation != null) {
        if (widget.presetOperation == HandheldOperation.customerDelivery &&
            widget.presetCustomer != null) {
          completed = await showCustomerDeliverySheet(
            context: context,
            controller: widget.controller,
            targets: latestTargets,
            preselectedCustomer: widget.presetCustomer,
          );
        } else {
          completed = await executeHandheldOperation(
            context: context,
            controller: widget.controller,
            operation: widget.presetOperation!,
            targets: latestTargets,
          );
        }
      } else {
        completed = await showOperationPickerAndExecute(
          context: context,
          controller: widget.controller,
          targets: latestTargets,
        );
      }
    } finally {
      _isHandlingModal = false;
    }

    if (completed && mounted) {
      setState(() => _batchCylinders.clear());
    }
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.presetOperation;
    final titleText = widget.selectionModeTitle ??
        (preset != null ? preset.title : 'QR Kod Okuyucu');

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Live Industrial Speed Camera Preview
          MobileScanner(
            controller: _scannerController,
            onDetect: _onDetect,
            errorBuilder: (context, error) {
              return Container(
                color: const Color(0xFF101824),
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.videocam_off_rounded,
                      color: Colors.white70,
                      size: 56,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Kamera başlatılamadı',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      error.errorDetails?.message ??
                          'Kamera iznini kontrol edin veya manuel QR girişini kullanın.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _openManualEntry,
                      icon: const Icon(Icons.keyboard_rounded),
                      label: const Text('Manuel QR / Seri No Gir'),
                    ),
                  ],
                ),
              );
            },
          ),

          // Center Target Reticle Overlay
          IgnorePointer(
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _flashSuccessFrame
                        ? const Color(0xFF22C55E)
                        : Colors.white.withValues(alpha: 0.9),
                    width: _flashSuccessFrame ? 5 : 3,
                  ),
                  color: _flashSuccessFrame
                      ? const Color(0xFF22C55E).withValues(alpha: 0.18)
                      : Colors.transparent,
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _serialMode
                          ? 'SERİ MOD • 2 sn çift okuma koruması aktif'
                          : 'TEKLİ MOD • QR kodu çerçeveye tutun',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Top HUD Controls (Back, Title, Torch, Sound, Manual QR, Mode Switch)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _OverlayIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Geri',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.62),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            titleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Torch (Flaş) Toggle Button
                      ValueListenableBuilder<MobileScannerState>(
                        valueListenable: _scannerController,
                        builder: (context, state, _) {
                          final isOn = state.torchState == TorchState.on;
                          return _OverlayIconButton(
                            icon: isOn
                                ? Icons.flashlight_on_rounded
                                : Icons.flashlight_off_rounded,
                            tooltip: 'Flaş Aç/Kapat',
                            highlighted: isOn,
                            onTap: () => _scannerController.toggleTorch(),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      // Manual QR button
                      _OverlayIconButton(
                        icon: Icons.keyboard_rounded,
                        tooltip: 'Manuel QR Gir',
                        onTap: _openManualEntry,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Single vs Serial Scan Mode Toggle
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModeTabButton(
                            label: 'Tekli Okutma',
                            icon: Icons.center_focus_strong_rounded,
                            selected: !_serialMode,
                            onTap: () => setState(() => _serialMode = false),
                          ),
                        ),
                        Expanded(
                          child: _ModeTabButton(
                            label: 'Seri Okutma (${_batchCylinders.length})',
                            icon: Icons.burst_mode_rounded,
                            selected: _serialMode,
                            onTap: () => setState(() => _serialMode = true),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (_bannerText != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _bannerColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _bannerText!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Bottom Serial Batch Tray OR Quick Action Hint
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: _serialMode
                  ? _buildSerialBottomTray(context)
                  : _buildSingleBottomHint(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleBottomHint(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.bolt_rounded, color: AppColors.accent, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.presetOperation != null
                  ? 'Okutulan tüp doğrudan "${widget.presetOperation!.title}" işlemine yönlendirilir.'
                  : 'Kayıtlı tüp → Sorgulama Kartı • Kayıtsız QR → Yeni Tüp Tanımla',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _serialMode = true),
            child: const Text(
              'Seri Mod',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSerialBottomTray(BuildContext context) {
    final preset = widget.presetOperation;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF101926).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_batchCylinders.length} TÜP',
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Arka arkaya okutun (ekrana dokunmadan)',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_batchCylinders.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _batchCylinders.clear()),
                  child: const Text(
                    'Temizle',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
            ],
          ),
          if (_batchCylinders.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 58,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _batchCylinders.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (ctx, idx) {
                  final cyl = _batchCylinders[idx];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              cyl.displayCode,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                            Text(
                              '${cyl.gasType} ${cyl.volumeLiters}L',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        CylinderStatusBadge(
                          status: cyl.status,
                          locationType: cyl.locationType,
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _batchCylinders.removeAt(idx)),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _batchCylinders.isEmpty ? null : _executeBatch,
            style: FilledButton.styleFrom(
              backgroundColor: preset?.color ?? AppColors.statusFull,
              disabledBackgroundColor: Colors.white12,
              minimumSize: const Size(double.infinity, 54),
            ),
            icon: Icon(
              widget.selectionModeTitle != null
                  ? Icons.add_task_rounded
                  : (preset?.icon ?? Icons.checklist_rounded),
            ),
            label: Text(
              _batchCylinders.isEmpty
                  ? 'Okutma Bekleniyor...'
                  : widget.selectionModeTitle != null
                      ? 'Seçime Ekle (${_batchCylinders.length} Tüp)'
                      : preset != null
                          ? '${preset.title} (${_batchCylinders.length} Tüp)'
                          : 'İşlem Uygula (${_batchCylinders.length} Tüp)',
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: highlighted
            ? AppColors.accent
            : Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(
              icon,
              color: highlighted ? Colors.black : Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? AppColors.primary : Colors.white70,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.primary : Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
