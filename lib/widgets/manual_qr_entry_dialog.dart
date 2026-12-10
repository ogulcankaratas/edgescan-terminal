import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';

/// Manual QR entry sheet for scratched/unreadable QR labels or quick demo tests.
Future<String?> showManualQrEntrySheet({
  required BuildContext context,
  required AppController controller,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _ManualQrEntrySheet(controller: controller),
  );
}

class _ManualQrEntrySheet extends StatefulWidget {
  const _ManualQrEntrySheet({required this.controller});
  final AppController controller;

  @override
  State<_ManualQrEntrySheet> createState() => _ManualQrEntrySheetState();
}

class _ManualQrEntrySheetState extends State<_ManualQrEntrySheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit([String? preset]) {
    final value = (preset ?? _ctrl.text).trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final samples = <({String label, String qr})>[
      (label: 'Düz Seri No (Depoda Dolu)', qr: 'OX-2025-00101'),
      (
        label: 'URL QR (Müşteride Zimmetli)',
        qr: 'https://gaz.firma.com/t/OX-2025-00104',
      ),
      (label: 'Depoda Boş (Dolum Bekliyor)', qr: 'OX-2025-00103'),
      (
        label: 'Yeni / Kayıtsız QR Testi',
        qr: 'https://gaz.firma.com/t/NEW-${DateTime.now().millisecondsSinceEpoch % 10000}',
      ),
    ];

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
            'Manuel QR / Seri No Girişi',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Hasarlı QR etiketleri için ham QR metnini veya seri numarasını yazabilirsiniz.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Ham QR Metni / Seri Numarası',
              hintText: 'Örn: OX-2025-00101 veya https://...',
              prefixIcon: Icon(Icons.qr_code_rounded),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.search_rounded),
            label: const Text('Sorgula / Okut'),
          ),
          const SizedBox(height: 16),
          Text(
            'Hızlı Test QR Örnekleri',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: samples.map((s) {
              return ActionChip(
                avatar: const Icon(Icons.qr_code_2_rounded, size: 16),
                label: Text(s.label, style: const TextStyle(fontSize: 12)),
                onPressed: () => _submit(s.qr),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
