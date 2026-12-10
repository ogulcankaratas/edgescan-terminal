import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../state/app_controller.dart';
import '../widgets/admin_sheets.dart';
import '../widgets/sync_status_banner.dart';
import 'customers_tab_screen.dart';
import 'movements_tab_screen.dart';
import 'scan_tab_screen.dart';
import 'warehouse_tab_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final user = c.currentUser;

    final pages = [
      ScanTabScreen(controller: c),
      WarehouseTabScreen(controller: c),
      CustomersTabScreen(controller: c),
      MovementsTabScreen(controller: c),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(AppConstants.appName),
            if (user != null)
              Text(
                '${user.fullName} • ${user.role.label}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: c.isDarkMode ? 'Açık Tema' : 'Koyu Depo Teması',
            onPressed: c.toggleDarkMode,
            icon: Icon(
              c.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Menü',
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (value) {
              switch (value) {
                case 'sync':
                  showCloudflareSettingsSheet(context: context, controller: c);
                case 'report':
                  showEmployeeReportSheet(context: context, controller: c);
                case 'csv':
                  showCsvImportSheet(context: context, controller: c);
                case 'gas':
                  showAddGasTypeSheet(context: context, controller: c);
                case 'customer':
                  showAddCustomerSheet(context: context, controller: c);
                case 'logout':
                  c.logout();
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'sync',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.cloud_sync_rounded),
                  title: Text('Cloudflare D1 & Senkronizasyon'),
                ),
              ),
              const PopupMenuItem(
                value: 'report',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.assessment_rounded),
                  title: Text('Günlük Personel Raporu'),
                ),
              ),
              if (c.isAdmin) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'customer',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.add_business_rounded),
                    title: Text('Yeni Müşteri Tanımla'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'gas',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.propane_tank_rounded),
                    title: Text('Yeni Gaz Türü Tanımla'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'csv',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.upload_file_rounded),
                    title: Text('CSV Toplu Tüp İçe Aktar'),
                  ),
                ),
              ],
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.logout_rounded, color: Colors.red),
                  title: Text(
                    'Çıkış Yap',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          SyncStatusBanner(
            controller: c,
            onTapSettings: () =>
                showCloudflareSettingsSheet(context: context, controller: c),
          ),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: pages,
            ),
          ),
        ],
      ),
      // Strictly 4 NavigationBar destinations as specified:
      // Tara (Kamera), Depo Stoğu, Müşteriler, Hareketler
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: Icon(Icons.qr_code_scanner_rounded),
            label: 'Tara',
          ),
          NavigationDestination(
            icon: Icon(Icons.warehouse_outlined),
            selectedIcon: Icon(Icons.warehouse_rounded),
            label: 'Depo Stoğu',
          ),
          NavigationDestination(
            icon: Icon(Icons.business_outlined),
            selectedIcon: Icon(Icons.business_rounded),
            label: 'Müşteriler',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'Hareketler',
          ),
        ],
      ),
    );
  }
}
