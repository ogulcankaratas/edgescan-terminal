import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../state/app_controller.dart';

// =============================================================================
// 1. YENİ MÜŞTERİ TANIMLA (YÖNETİCİ)
// =============================================================================
Future<void> showAddCustomerSheet({
  required BuildContext context,
  required AppController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _AddCustomerSheet(controller: controller),
  );
}

class _AddCustomerSheet extends StatefulWidget {
  const _AddCustomerSheet({required this.controller});
  final AppController controller;

  @override
  State<_AddCustomerSheet> createState() => _AddCustomerSheetState();
}

class _AddCustomerSheetState extends State<_AddCustomerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _cityCtrl.dispose();
    _addressCtrl.dispose();
    _taxCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.controller.addCustomer(
        name: _nameCtrl.text,
        contactPerson: _contactCtrl.text,
        phone: _phoneCtrl.text,
        city: _cityCtrl.text,
        address: _addressCtrl.text,
        taxNumber: _taxCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${_nameCtrl.text.trim()}" müşterisi eklendi.')),
        );
        Navigator.of(context).pop();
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
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Yeni Müşteri Tanımla',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Firma / Müşteri Adı *',
                  prefixIcon: Icon(Icons.business_rounded),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Firma adı zorunludur' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _contactCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Yetkili Kişi',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _cityCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Şehir',
                        prefixIcon: Icon(Icons.location_city_rounded),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefon',
                        prefixIcon: Icon(Icons.phone_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _taxCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Vergi No',
                        prefixIcon: Icon(Icons.receipt_long_rounded),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Adres',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.add_business_rounded),
                label: Text(_saving ? 'Kaydediliyor...' : 'Müşteriyi Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 2. YENİ GAZ TÜRÜ TANIMLA (YÖNETİCİ)
// =============================================================================
Future<void> showAddGasTypeSheet({
  required BuildContext context,
  required AppController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _AddGasTypeSheet(controller: controller),
  );
}

class _AddGasTypeSheet extends StatefulWidget {
  const _AddGasTypeSheet({required this.controller});
  final AppController controller;

  @override
  State<_AddGasTypeSheet> createState() => _AddGasTypeSheetState();
}

class _AddGasTypeSheetState extends State<_AddGasTypeSheet> {
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _volumesCtrl = TextEditingController(text: '10, 40, 50');
  String _selectedColor = '#1565C0';
  bool _saving = false;

  static const _palette = [
    '#1565C0',
    '#2E7D32',
    '#00838F',
    '#C62828',
    '#EF6C00',
    '#6A1B9A',
    '#455A64',
    '#AD1457',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _volumesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    if (name.isEmpty || code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gaz adı ve kısa kodu zorunludur.')),
      );
      return;
    }

    final vols = _volumesCtrl.text
        .split(RegExp(r'[,;\s]+'))
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .where((v) => v > 0)
        .toList();

    setState(() => _saving = true);
    try {
      await widget.controller.addGasType(
        name: name,
        code: code,
        colorHex: _selectedColor,
        defaultVolumes: vols.isEmpty ? const [10, 40, 50] : vols,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"$name ($code)" gaz türü eklendi.')),
        );
        Navigator.of(context).pop();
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Yeni Gaz Türü Tanımla',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Gaz Adı *',
                      hintText: 'Örn: Helyum',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Kod *',
                      hintText: 'He',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _volumesCtrl,
              decoration: const InputDecoration(
                labelText: 'Standart Hacimler (Litre)',
                hintText: '10, 20, 40, 50',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Etiket Rengi',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _palette.map((hex) {
                final color = Color(
                  int.parse('FF${hex.replaceAll('#', '')}', radix: 16),
                );
                final selected = hex == _selectedColor;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = hex),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.black : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check_rounded, color: Colors.white)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.propane_tank_rounded),
              label: Text(_saving ? 'Kaydediliyor...' : 'Gaz Türünü Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 3. CSV TOPLU TÜP İÇE AKTARMA (YÖNETİCİ)
// =============================================================================
Future<void> showCsvImportSheet({
  required BuildContext context,
  required AppController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _CsvImportSheet(controller: controller),
  );
}

class _CsvImportSheet extends StatefulWidget {
  const _CsvImportSheet({required this.controller});
  final AppController controller;

  @override
  State<_CsvImportSheet> createState() => _CsvImportSheetState();
}

class _CsvImportSheetState extends State<_CsvImportSheet> {
  final _csvCtrl = TextEditingController();
  bool _importing = false;
  CsvImportResult? _result;
  String? _selectedFileName;

  static const _sampleCsv = '''raw_qr_value,gas_type,volume_liters,status,notes
OX-2026-00901,Oksijen,50,full,Depo A Rafi
https://gaz.firma.com/t/OX-2026-00902,Oksijen,50,empty,Dolum bekliyor
AR-2026-00903,Argon,50,full,Saf Argon 99.999
CO2-2026-00904,CO2,40,full,Gida tipi CO2''';

  @override
  void dispose() {
    _csvCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'CSV Tüp Listesi Seçin',
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);

      setState(() {
        _selectedFileName = file.name;
        _csvCtrl.text = content;
        _result = null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dosya okunamadı: $e')),
        );
      }
    }
  }

  Future<void> _runImport() async {
    if (_csvCtrl.text.trim().isEmpty) return;
    setState(() => _importing = true);
    try {
      final res = await widget.controller.importCylindersFromCsv(_csvCtrl.text);
      if (mounted) {
        setState(() => _result = res);
      }
    } finally {
      if (mounted) setState(() => _importing = false);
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CSV ile Toplu Tüp İçe Aktar',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sütunlar: raw_qr_value, gas_type, volume_liters, status (full/empty), notes. Virgül (,) veya noktalı virgül (;) otomatik algılanır.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.upload_file_rounded),
                    label: Text(_selectedFileName ?? 'CSV Dosyası Seç'),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _csvCtrl.text = _sampleCsv;
                      _selectedFileName = 'örnek_şablon.csv';
                      _result = null;
                    });
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Örnek Yükle'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _csvCtrl,
              maxLines: 7,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                labelText: 'CSV İçeriği',
                hintText: 'raw_qr_value,gas_type,volume_liters,status,notes',
                alignLabelWithHint: true,
              ),
            ),
            if (_result != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.statusFullBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.statusFull.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'İçe Aktarım Özeti',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.statusFull,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Eklenen: ${_result!.importedCount} • Zaten Kayıtlı: ${_result!.duplicateCount} • Hatalı: ${_result!.errorCount}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (_result!.errors.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        _result!.errors.take(3).join('\n'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.statusEmpty,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _importing ? null : _runImport,
              icon: const Icon(Icons.file_download_done_rounded),
              label: Text(
                _importing ? 'İçe Aktarılıyor...' : 'Tüpleri İçe Aktar',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 4. ÇALIŞAN BAZLI GÜNLÜK İŞLEM RAPORU (YÖNETİCİ)
// =============================================================================
Future<void> showEmployeeReportSheet({
  required BuildContext context,
  required AppController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) {
      final stats = controller.todayEmployeeStats;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Çalışan Bazlı Günlük Rapor',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            Text(
              'Tarih: ${DateFormatter.formatDate(DateTime.now())} • Toplam ${controller.todayTransactionCount} işlem',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            if (stats.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text('Bugün henüz işlem kaydedilmedi.')),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: stats.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final s = stats[idx];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  radius: 18,
                                  child: Text(
                                    s.userName.isNotEmpty
                                        ? s.userName[0].toUpperCase()
                                        : '?',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    s.userName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Chip(
                                  label: Text(
                                    '${s.totalOperations} işlem',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _MiniStat(
                                  label: 'Teslimat',
                                  count: s.deliveries,
                                  color: AppColors.statusCustomer,
                                ),
                                _MiniStat(
                                  label: 'Boş İade',
                                  count: s.returns,
                                  color: AppColors.statusEmpty,
                                ),
                                _MiniStat(
                                  label: 'Depo Giriş',
                                  count: s.warehouseEntries,
                                  color: AppColors.primary,
                                ),
                                _MiniStat(
                                  label: 'Dolum',
                                  count: s.refills,
                                  color: AppColors.statusFull,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

// =============================================================================
// 5. CLOUDFLARE WORKERS + D1 + DURABLE OBJECTS BAĞLANTI AYARLARI
// =============================================================================
Future<void> showCloudflareSettingsSheet({
  required BuildContext context,
  required AppController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _CloudflareSettingsSheet(controller: controller),
  );
}

class _CloudflareSettingsSheet extends StatefulWidget {
  const _CloudflareSettingsSheet({required this.controller});
  final AppController controller;

  @override
  State<_CloudflareSettingsSheet> createState() =>
      _CloudflareSettingsSheetState();
}

class _CloudflareSettingsSheetState extends State<_CloudflareSettingsSheet> {
  late final TextEditingController _urlCtrl;
  bool _busy = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.controller.cloudflareApiUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _testHealth() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    final res = await widget.controller.testCloudflareConnection(_urlCtrl.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _statusIsError = !res.ok;
        _statusMessage = res.ok
            ? 'Cloudflare Worker erişilebilir! D1 veritabanında ${res.cylindersCount} tüp kayıtlı.'
            : 'Bağlantı başarısız: ${res.error ?? "Bilinmeyen hata"}';
      });
    }
  }

  Future<void> _connectAndSync() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      final report = await widget.controller.configureCloudflare(
        url: _urlCtrl.text,
      );
      if (mounted) {
        setState(() {
          if (report.errorMessage != null) {
            _statusIsError = true;
            _statusMessage = 'Uyarı: ${report.errorMessage}';
          } else {
            _statusIsError = false;
            _statusMessage =
                'Cloudflare D1 bağlandı! ${report.pushedCount} kayıt gönderildi, güncel veriler çekildi.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusIsError = true;
          _statusMessage = 'Hata: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
                    Icons.cloud_sync_rounded,
                    color: AppColors.accent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Cloudflare D1 & Realtime',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Uygulama varsayılan olarak Cloudflare Workers + D1 SQLite veritabanı ve Durable Objects WebSocket canlı senkronizasyonuyla çalışır. İnternet kesildiğinde işlemler yerel Hive kuyruğuna alınır.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Durum: ${c.isCloudConnected ? "Cloudflare Workers + D1 Aktif" : "Sadece Yerel / Çevrimdışı Mod"}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ağ: ${c.isOnline ? "Çevrimiçi" : "Çevrimdışı"} • Canlı WebSocket: ${c.isRealtimeConnected ? "Bağlı" : "Beklemede"} • Kuyruk: ${c.pendingSyncCount}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (c.lastSyncAt != null)
                      Text(
                        'Son Eşitleme: ${DateFormatter.formatDateTime(c.lastSyncAt!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Cloudflare Worker API URL',
                hintText: 'https://gaz-takip-api.xxx.workers.dev',
                prefixIcon: Icon(Icons.public_rounded),
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _statusMessage!,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _statusIsError
                      ? AppColors.statusEmpty
                      : AppColors.statusFull,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _testHealth,
                    icon: const Icon(Icons.health_and_safety_rounded),
                    label: const Text('Test Et'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _connectAndSync,
                    icon: const Icon(Icons.sync_rounded),
                    label: Text(
                      _busy ? 'İşleniyor...' : 'Bağlan ve Eşitle',
                    ),
                  ),
                ),
              ],
            ),
            if (c.isCloudConnected) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        await c.disconnectCloudflare();
                        if (mounted) {
                          setState(() {
                            _statusIsError = false;
                            _statusMessage = 'Yerel çevrimdışı moda geçildi.';
                          });
                        }
                      },
                icon: const Icon(Icons.cloud_off_rounded, size: 18),
                label: const Text('Bulut Eşitlemeyi Duraklat (Yerel Mod)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
