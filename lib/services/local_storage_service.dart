import 'package:hive_flutter/hive_flutter.dart';

import '../core/constants/app_constants.dart';
import '../models/app_user.dart';
import '../models/customer.dart';
import '../models/cylinder.dart';
import '../models/cylinder_transaction.dart';
import '../models/gas_type.dart';
import '../models/sync_queue_item.dart';

class LocalStorageService {
  late Box<dynamic> _settingsBox;
  late Box<dynamic> _usersBox;
  late Box<dynamic> _gasTypesBox;
  late Box<dynamic> _customersBox;
  late Box<dynamic> _cylindersBox;
  late Box<dynamic> _transactionsBox;
  late Box<dynamic> _syncQueueBox;

  bool _initialized = false;

  Future<void> init({String? customPath}) async {
    if (_initialized) return;

    if (customPath != null) {
      Hive.init(customPath);
    } else {
      await Hive.initFlutter();
    }

    _settingsBox = await Hive.openBox<dynamic>(AppConstants.boxSettings);
    _usersBox = await Hive.openBox<dynamic>(AppConstants.boxUsers);
    _gasTypesBox = await Hive.openBox<dynamic>(AppConstants.boxGasTypes);
    _customersBox = await Hive.openBox<dynamic>(AppConstants.boxCustomers);
    _cylindersBox = await Hive.openBox<dynamic>(AppConstants.boxCylinders);
    _transactionsBox =
        await Hive.openBox<dynamic>(AppConstants.boxTransactions);
    _syncQueueBox = await Hive.openBox<dynamic>(AppConstants.boxSyncQueue);

    _initialized = true;

    if (_settingsBox.get(AppConstants.keySeeded) != true) {
      await seedInitialDemoData();
      await _settingsBox.put(AppConstants.keySeeded, true);
    }
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------
  String? get currentUserId =>
      _settingsBox.get(AppConstants.keyCurrentUserId)?.toString();

  Future<void> setCurrentUserId(String? userId) async {
    if (userId == null) {
      await _settingsBox.delete(AppConstants.keyCurrentUserId);
    } else {
      await _settingsBox.put(AppConstants.keyCurrentUserId, userId);
    }
  }

  String get cloudflareApiUrl {
    final stored =
        _settingsBox.get(AppConstants.keyCloudflareUrl)?.toString().trim() ??
            '';
    if (stored.isNotEmpty) return stored;
    return AppConstants.defaultCloudflareApiUrl;
  }

  bool get isCloudSyncEnabled {
    final raw = _settingsBox.get(AppConstants.keyCloudSyncEnabled);
    if (raw == null) return true;
    return raw == true;
  }

  String? get cloudflareAuthToken =>
      _settingsBox.get(AppConstants.keyCloudflareAuthToken)?.toString();

  Future<void> saveCloudflareConfig({
    required String url,
    bool enabled = true,
  }) async {
    await _settingsBox.put(AppConstants.keyCloudflareUrl, url.trim());
    await _settingsBox.put(AppConstants.keyCloudSyncEnabled, enabled);
  }

  Future<void> setCloudflareAuthToken(String? token) async {
    if (token == null || token.trim().isEmpty) {
      await _settingsBox.delete(AppConstants.keyCloudflareAuthToken);
    } else {
      await _settingsBox.put(AppConstants.keyCloudflareAuthToken, token.trim());
    }
  }

  Future<void> disableCloudSync() async {
    await _settingsBox.put(AppConstants.keyCloudSyncEnabled, false);
    await _settingsBox.delete(AppConstants.keyCloudflareAuthToken);
  }

  bool get isDarkMode => _settingsBox.get(AppConstants.keyDarkMode) == true;

  Future<void> setDarkMode(bool value) async {
    await _settingsBox.put(AppConstants.keyDarkMode, value);
  }

  DateTime? get lastSyncAt {
    final raw = _settingsBox.get(AppConstants.keyLastSyncAt)?.toString();
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  Future<void> setLastSyncAt(DateTime time) async {
    await _settingsBox.put(
      AppConstants.keyLastSyncAt,
      time.toUtc().toIso8601String(),
    );
  }

  // ---------------------------------------------------------------------------
  // Users
  // ---------------------------------------------------------------------------
  List<AppUser> getUsers() {
    return _usersBox.values
        .map((e) => AppUser.fromMap(_deepCastMap(e)))
        .where((u) => u.isActive)
        .toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  Future<void> saveUser(AppUser user) async {
    await _usersBox.put(user.id, user.toMap());
  }

  Future<void> replaceUsers(List<AppUser> users) async {
    for (final user in users) {
      // Preserve locally cached offline PIN when remote /api/sync/pull omits pin_code
      final existingRaw = _usersBox.get(user.id);
      var toSave = user;
      if (user.pinCode.isEmpty && existingRaw != null) {
        final existing = AppUser.fromMap(_deepCastMap(existingRaw));
        toSave = AppUser(
          id: user.id,
          fullName: user.fullName,
          username: user.username,
          email: user.email,
          role: user.role,
          pinCode: existing.pinCode,
          vehiclePlate: user.vehiclePlate,
          phone: user.phone,
          isActive: user.isActive,
        );
      }
      await _usersBox.put(toSave.id, toSave.toMap());
    }
  }

  // ---------------------------------------------------------------------------
  // Gas Types
  // ---------------------------------------------------------------------------
  List<GasType> getGasTypes() {
    return _gasTypesBox.values
        .map((e) => GasType.fromMap(_deepCastMap(e)))
        .where((g) => g.isActive)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> saveGasType(GasType gasType) async {
    await _gasTypesBox.put(gasType.id, gasType.toMap());
  }

  Future<void> saveGasTypes(List<GasType> gasTypes) async {
    for (final gas in gasTypes) {
      await _gasTypesBox.put(gas.id, gas.toMap());
    }
  }

  // ---------------------------------------------------------------------------
  // Customers
  // ---------------------------------------------------------------------------
  List<Customer> getCustomers() {
    return _customersBox.values
        .map((e) => Customer.fromMap(_deepCastMap(e)))
        .where((c) => c.isActive)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<void> saveCustomer(Customer customer) async {
    await _customersBox.put(customer.id, customer.toMap());
  }

  Future<void> saveCustomers(List<Customer> customers) async {
    for (final customer in customers) {
      await _customersBox.put(customer.id, customer.toMap());
    }
  }

  // ---------------------------------------------------------------------------
  // Cylinders
  // ---------------------------------------------------------------------------
  List<Cylinder> getCylinders() {
    return _cylindersBox.values
        .map((e) => Cylinder.fromMap(_deepCastMap(e)))
        .toList()
      ..sort((a, b) => b.lastTransactionAt.compareTo(a.lastTransactionAt));
  }

  Future<void> saveCylinder(Cylinder cylinder) async {
    await _cylindersBox.put(cylinder.id, cylinder.toMap());
  }

  Future<void> saveCylinders(List<Cylinder> cylinders) async {
    for (final c in cylinders) {
      await _cylindersBox.put(c.id, c.toMap());
    }
  }

  // ---------------------------------------------------------------------------
  // Transactions
  // ---------------------------------------------------------------------------
  List<CylinderTransaction> getTransactions() {
    return _transactionsBox.values
        .map((e) => CylinderTransaction.fromMap(_deepCastMap(e)))
        .toList()
      ..sort((a, b) => b.clientTimestamp.compareTo(a.clientTimestamp));
  }

  Future<void> saveTransaction(CylinderTransaction tx) async {
    await _transactionsBox.put(tx.id, tx.toLocalMap());
  }

  Future<void> saveTransactions(List<CylinderTransaction> list) async {
    for (final tx in list) {
      await _transactionsBox.put(tx.id, tx.toLocalMap());
    }
  }

  Future<void> markTransactionSynced(String txId) async {
    final raw = _transactionsBox.get(txId);
    if (raw != null) {
      final tx = CylinderTransaction.fromMap(_deepCastMap(raw));
      await _transactionsBox.put(txId, tx.copyWith(isSynced: true).toLocalMap());
    }
  }

  // ---------------------------------------------------------------------------
  // Offline Sync Queue
  // ---------------------------------------------------------------------------
  List<SyncQueueItem> getSyncQueue() {
    final items = _syncQueueBox.values
        .map((e) => SyncQueueItem.fromMap(_deepCastMap(e)))
        .toList();
    items.sort((a, b) {
      final p = a.entityType.priority.compareTo(b.entityType.priority);
      if (p != 0) return p;
      return a.createdAt.compareTo(b.createdAt);
    });
    return items;
  }

  Future<void> enqueueSync(SyncQueueItem item) async {
    // Coalesce repeated updates to the same non-transaction entity
    if (item.entityType != SyncEntityType.transaction) {
      final existingKey = _syncQueueBox.keys.cast<dynamic>().firstWhere(
        (k) {
          final existing = _syncQueueBox.get(k);
          if (existing == null) return false;
          final parsed = SyncQueueItem.fromMap(_deepCastMap(existing));
          return parsed.entityType == item.entityType &&
              parsed.entityId == item.entityId;
        },
        orElse: () => null,
      );
      if (existingKey != null) {
        await _syncQueueBox.put(existingKey, item.toMap());
        return;
      }
    }
    await _syncQueueBox.put(item.id, item.toMap());
  }

  Future<void> removeSyncItem(String id) async {
    await _syncQueueBox.delete(id);
  }

  Future<void> updateSyncItem(SyncQueueItem item) async {
    await _syncQueueBox.put(item.id, item.toMap());
  }

  int get pendingSyncCount => _syncQueueBox.length;

  // ---------------------------------------------------------------------------
  // Initial Seed Data (Mirrors cloudflare-backend/migrations/0002_seed.sql)
  // ---------------------------------------------------------------------------
  Future<void> seedInitialDemoData() async {
    final now = DateTime.now();

    final users = <AppUser>[
      const AppUser(
        id: '11111111-1111-1111-1111-111111111101',
        fullName: 'Ahmet Yılmaz',
        username: 'admin',
        email: 'ahmet@gaztakip.com',
        role: UserRole.admin,
        pinCode: '1234',
        phone: '0532 100 00 01',
      ),
      const AppUser(
        id: '11111111-1111-1111-1111-111111111102',
        fullName: 'Mehmet Kaya',
        username: 'mehmet',
        email: 'mehmet@gaztakip.com',
        role: UserRole.staff,
        pinCode: '1111',
        vehiclePlate: '34 GAZ 102',
        phone: '0532 100 00 02',
      ),
      const AppUser(
        id: '11111111-1111-1111-1111-111111111103',
        fullName: 'Mustafa Demir',
        username: 'mustafa',
        email: 'mustafa@gaztakip.com',
        role: UserRole.staff,
        pinCode: '2222',
        vehiclePlate: '34 GAZ 103',
        phone: '0532 100 00 03',
      ),
      const AppUser(
        id: '11111111-1111-1111-1111-111111111104',
        fullName: 'Ali Çelik',
        username: 'ali',
        email: 'ali@gaztakip.com',
        role: UserRole.staff,
        pinCode: '3333',
        vehiclePlate: '34 GAZ 104',
        phone: '0532 100 00 04',
      ),
    ];
    await replaceUsers(users);

    final gasTypes = <GasType>[
      const GasType(
        id: '55555555-5555-5555-5555-555555555501',
        name: 'Oksijen',
        code: 'O2',
        colorHex: '#1565C0',
        defaultVolumes: [10, 20, 40, 50],
      ),
      const GasType(
        id: '55555555-5555-5555-5555-555555555502',
        name: 'Azot',
        code: 'N2',
        colorHex: '#2E7D32',
        defaultVolumes: [10, 40, 50],
      ),
      const GasType(
        id: '55555555-5555-5555-5555-555555555503',
        name: 'Argon',
        code: 'Ar',
        colorHex: '#00838F',
        defaultVolumes: [10, 40, 50],
      ),
      const GasType(
        id: '55555555-5555-5555-5555-555555555504',
        name: 'CO2',
        code: 'CO2',
        colorHex: '#455A64',
        defaultVolumes: [10, 20, 40, 50],
      ),
      const GasType(
        id: '55555555-5555-5555-5555-555555555505',
        name: 'Asetilen',
        code: 'C2H2',
        colorHex: '#C62828',
        defaultVolumes: [10, 40],
      ),
      const GasType(
        id: '55555555-5555-5555-5555-555555555506',
        name: 'LPG',
        code: 'LPG',
        colorHex: '#EF6C00',
        defaultVolumes: [12, 24, 45],
      ),
    ];
    await saveGasTypes(gasTypes);

    final customers = <Customer>[
      Customer(
        id: '22222222-2222-2222-2222-222222222201',
        name: 'Anadolu Metal Sanayi A.Ş.',
        taxNumber: '1234567890',
        contactPerson: 'Hakan Arslan',
        phone: '0216 444 10 01',
        address: 'İMES Sanayi Sitesi C Blok No:14 Ümraniye',
        city: 'İstanbul',
        createdBy: users.first.id,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      Customer(
        id: '22222222-2222-2222-2222-222222222202',
        name: 'Marmara Kaynak ve Çelik Ltd.',
        taxNumber: '2345678901',
        contactPerson: 'Serkan Yıldız',
        phone: '0262 658 20 02',
        address: 'GOSB İhsan Dede Cad. No:42 Gebze',
        city: 'Kocaeli',
        createdBy: users.first.id,
        createdAt: now.subtract(const Duration(days: 22)),
      ),
      Customer(
        id: '22222222-2222-2222-2222-222222222203',
        name: 'Özel Şifa Hastanesi',
        taxNumber: '3456789012',
        contactPerson: 'Dr. Selin Öztürk',
        phone: '0212 333 30 03',
        address: 'Bağdat Cad. No:215 Kadıköy',
        city: 'İstanbul',
        createdBy: users.first.id,
        createdAt: now.subtract(const Duration(days: 15)),
      ),
      Customer(
        id: '22222222-2222-2222-2222-222222222204',
        name: 'Kuzey Gıda Soğutma San. Tic.',
        taxNumber: '4567890123',
        contactPerson: 'Murat Şahin',
        phone: '0216 590 40 04',
        address: 'Tuzla Deri OSB 5. Yol No:8',
        city: 'İstanbul',
        createdBy: users.first.id,
        createdAt: now.subtract(const Duration(days: 10)),
      ),
    ];
    await saveCustomers(customers);

    final cylinders = <Cylinder>[
      Cylinder(
        id: '33333333-3333-3333-3333-333333333301',
        rawQrValue: 'OX-2025-00101',
        serialNumber: 'OX-2025-00101',
        gasType: 'Oksijen',
        volumeLiters: 50,
        status: CylinderStatus.full,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[1].id,
        lastUpdatedByName: users[1].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 3)),
        createdAt: now.subtract(const Duration(days: 60)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333302',
        rawQrValue: 'https://gaz.firma.com/t/OX-2025-00102',
        serialNumber: 'OX-2025-00102',
        gasType: 'Oksijen',
        volumeLiters: 50,
        status: CylinderStatus.full,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[1].id,
        lastUpdatedByName: users[1].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 2)),
        createdAt: now.subtract(const Duration(days: 55)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333303',
        rawQrValue: 'AR-2025-00201',
        serialNumber: 'AR-2025-00201',
        gasType: 'Argon',
        volumeLiters: 50,
        status: CylinderStatus.full,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[2].id,
        lastUpdatedByName: users[2].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 4)),
        createdAt: now.subtract(const Duration(days: 50)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333304',
        rawQrValue: 'https://qr.endustrigaz.tr/id=CO2-40-00301',
        serialNumber: 'CO2-40-00301',
        gasType: 'CO2',
        volumeLiters: 40,
        status: CylinderStatus.full,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[2].id,
        lastUpdatedByName: users[2].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 1)),
        createdAt: now.subtract(const Duration(days: 45)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333305',
        rawQrValue: 'AZ-2025-00401',
        serialNumber: 'AZ-2025-00401',
        gasType: 'Azot',
        volumeLiters: 50,
        status: CylinderStatus.full,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[0].id,
        lastUpdatedByName: users[0].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 5)),
        createdAt: now.subtract(const Duration(days: 40)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333306',
        rawQrValue: 'AS-2025-00501',
        serialNumber: 'AS-2025-00501',
        gasType: 'Asetilen',
        volumeLiters: 40,
        status: CylinderStatus.full,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[3].id,
        lastUpdatedByName: users[3].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 2)),
        createdAt: now.subtract(const Duration(days: 35)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333307',
        rawQrValue: 'OX-2025-00103',
        serialNumber: 'OX-2025-00103',
        gasType: 'Oksijen',
        volumeLiters: 50,
        status: CylinderStatus.empty,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[1].id,
        lastUpdatedByName: users[1].fullName,
        lastTransactionAt: now.subtract(const Duration(minutes: 90)),
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333308',
        rawQrValue: 'AR-2025-00202',
        serialNumber: 'AR-2025-00202',
        gasType: 'Argon',
        volumeLiters: 50,
        status: CylinderStatus.empty,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[2].id,
        lastUpdatedByName: users[2].fullName,
        lastTransactionAt: now.subtract(const Duration(minutes: 45)),
        createdAt: now.subtract(const Duration(days: 28)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333309',
        rawQrValue: 'LPG-2025-00601',
        serialNumber: 'LPG-2025-00601',
        gasType: 'LPG',
        volumeLiters: 45,
        status: CylinderStatus.empty,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: users[3].id,
        lastUpdatedByName: users[3].fullName,
        lastTransactionAt: now.subtract(const Duration(minutes: 30)),
        createdAt: now.subtract(const Duration(days: 25)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333310',
        rawQrValue: 'https://gaz.firma.com/t/OX-2025-00104',
        serialNumber: 'OX-2025-00104',
        gasType: 'Oksijen',
        volumeLiters: 50,
        status: CylinderStatus.customerCustody,
        locationType: CylinderLocationType.customer,
        customerId: customers[2].id,
        lastUpdatedBy: users[1].id,
        lastUpdatedByName: users[1].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 6)),
        createdAt: now.subtract(const Duration(days: 20)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333311',
        rawQrValue: 'AR-2025-00203',
        serialNumber: 'AR-2025-00203',
        gasType: 'Argon',
        volumeLiters: 50,
        status: CylinderStatus.customerCustody,
        locationType: CylinderLocationType.customer,
        customerId: customers[0].id,
        lastUpdatedBy: users[1].id,
        lastUpdatedByName: users[1].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 5)),
        createdAt: now.subtract(const Duration(days: 18)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333312',
        rawQrValue: 'AS-2025-00502',
        serialNumber: 'AS-2025-00502',
        gasType: 'Asetilen',
        volumeLiters: 40,
        status: CylinderStatus.customerCustody,
        locationType: CylinderLocationType.customer,
        customerId: customers[1].id,
        lastUpdatedBy: users[2].id,
        lastUpdatedByName: users[2].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 4)),
        createdAt: now.subtract(const Duration(days: 15)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333313',
        rawQrValue: 'CO2-2025-00302',
        serialNumber: 'CO2-2025-00302',
        gasType: 'CO2',
        volumeLiters: 50,
        status: CylinderStatus.customerCustody,
        locationType: CylinderLocationType.customer,
        customerId: customers[3].id,
        lastUpdatedBy: users[3].id,
        lastUpdatedByName: users[3].fullName,
        lastTransactionAt: now.subtract(const Duration(hours: 2)),
        createdAt: now.subtract(const Duration(days: 12)),
      ),
      Cylinder(
        id: '33333333-3333-3333-3333-333333333314',
        rawQrValue: 'OX-2025-00105',
        serialNumber: 'OX-2025-00105',
        gasType: 'Oksijen',
        volumeLiters: 10,
        status: CylinderStatus.empty,
        locationType: CylinderLocationType.vehicle,
        holderUserId: users[1].id,
        lastUpdatedBy: users[1].id,
        lastUpdatedByName: users[1].fullName,
        lastTransactionAt: now.subtract(const Duration(minutes: 20)),
        createdAt: now.subtract(const Duration(days: 10)),
      ),
    ];
    await saveCylinders(cylinders);

    final txs = <CylinderTransaction>[
      CylinderTransaction(
        id: '44444444-4444-4444-4444-444444444401',
        cylinderId: cylinders[0].id,
        rawQrValue: cylinders[0].rawQrValue,
        actionType: TransactionActionType.refillComplete,
        previousStatus: 'empty',
        newStatus: 'full',
        previousLocation: 'warehouse',
        newLocation: 'warehouse',
        userId: users[1].id,
        userName: users[1].fullName,
        notes: 'Dolum hattı #1 tamamlandı',
        clientTimestamp: now.subtract(const Duration(hours: 3)),
        isSynced: true,
      ),
      CylinderTransaction(
        id: '44444444-4444-4444-4444-444444444402',
        cylinderId: cylinders[9].id,
        rawQrValue: cylinders[9].rawQrValue,
        actionType: TransactionActionType.customerDelivery,
        previousStatus: 'full',
        newStatus: 'customer_custody',
        previousLocation: 'warehouse',
        newLocation: 'customer',
        customerId: customers[2].id,
        customerName: customers[2].name,
        userId: users[1].id,
        userName: users[1].fullName,
        notes: 'Acil medikal oksijen sevkiyatı',
        clientTimestamp: now.subtract(const Duration(hours: 6)),
        isSynced: true,
      ),
      CylinderTransaction(
        id: '44444444-4444-4444-4444-444444444403',
        cylinderId: cylinders[10].id,
        rawQrValue: cylinders[10].rawQrValue,
        actionType: TransactionActionType.customerDelivery,
        previousStatus: 'full',
        newStatus: 'customer_custody',
        previousLocation: 'warehouse',
        newLocation: 'customer',
        customerId: customers[0].id,
        customerName: customers[0].name,
        userId: users[1].id,
        userName: users[1].fullName,
        notes: 'Kaynak atölyesi teslimatı',
        clientTimestamp: now.subtract(const Duration(hours: 5)),
        isSynced: true,
      ),
      CylinderTransaction(
        id: '44444444-4444-4444-4444-444444444404',
        cylinderId: cylinders[11].id,
        rawQrValue: cylinders[11].rawQrValue,
        actionType: TransactionActionType.customerDelivery,
        previousStatus: 'full',
        newStatus: 'customer_custody',
        previousLocation: 'warehouse',
        newLocation: 'customer',
        customerId: customers[1].id,
        customerName: customers[1].name,
        userId: users[2].id,
        userName: users[2].fullName,
        notes: 'Gebze sevkiyatı',
        clientTimestamp: now.subtract(const Duration(hours: 4)),
        isSynced: true,
      ),
      CylinderTransaction(
        id: '44444444-4444-4444-4444-444444444405',
        cylinderId: cylinders[6].id,
        rawQrValue: cylinders[6].rawQrValue,
        actionType: TransactionActionType.warehouseInEmpty,
        previousStatus: 'empty',
        newStatus: 'empty',
        previousLocation: 'vehicle',
        newLocation: 'warehouse',
        userId: users[1].id,
        userName: users[1].fullName,
        notes: 'Sahadan boş dönüş depoya alındı',
        clientTimestamp: now.subtract(const Duration(minutes: 90)),
        isSynced: true,
      ),
      CylinderTransaction(
        id: '44444444-4444-4444-4444-444444444406',
        cylinderId: cylinders[13].id,
        rawQrValue: cylinders[13].rawQrValue,
        actionType: TransactionActionType.customerReturnVehicle,
        previousStatus: 'customer_custody',
        newStatus: 'empty',
        previousLocation: 'customer',
        newLocation: 'vehicle',
        customerId: customers[2].id,
        customerName: customers[2].name,
        userId: users[1].id,
        userName: users[1].fullName,
        notes: 'Müşteriden boş iade araca yüklendi',
        clientTimestamp: now.subtract(const Duration(minutes: 20)),
        isSynced: true,
      ),
    ];
    await saveTransactions(txs);
  }

  Map<String, dynamic> _deepCastMap(dynamic value) {
    final map = <String, dynamic>{};
    if (value is Map) {
      for (final entry in value.entries) {
        final v = entry.value;
        if (v is Map) {
          map[entry.key.toString()] = _deepCastMap(v);
        } else if (v is List) {
          map[entry.key.toString()] = v.map((item) {
            return item is Map ? _deepCastMap(item) : item;
          }).toList();
        } else {
          map[entry.key.toString()] = v;
        }
      }
    }
    return map;
  }
}
