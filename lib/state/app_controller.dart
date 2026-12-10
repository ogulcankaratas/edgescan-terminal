import 'dart:async';

import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/date_formatter.dart';
import '../core/utils/qr_parser.dart';
import '../models/app_user.dart';
import '../models/customer.dart';
import '../models/cylinder.dart';
import '../models/cylinder_transaction.dart';
import '../models/gas_type.dart';
import '../models/sync_queue_item.dart';
import '../services/cloudflare_service.dart';
import '../services/local_storage_service.dart';
import '../services/sync_manager.dart';

class GasStockSummary {
  const GasStockSummary({
    required this.gasType,
    required this.warehouseFull,
    required this.warehouseEmpty,
    required this.inVehicle,
    required this.atCustomers,
  });

  final String gasType;
  final int warehouseFull;
  final int warehouseEmpty;
  final int inVehicle;
  final int atCustomers;

  int get total => warehouseFull + warehouseEmpty + inVehicle + atCustomers;
}

class EmployeeDailyStat {
  const EmployeeDailyStat({
    required this.userId,
    required this.userName,
    required this.totalOperations,
    required this.deliveries,
    required this.returns,
    required this.warehouseEntries,
    required this.refills,
    required this.registrations,
  });

  final String userId;
  final String userName;
  final int totalOperations;
  final int deliveries;
  final int returns;
  final int warehouseEntries;
  final int refills;
  final int registrations;
}

class CsvImportResult {
  const CsvImportResult({
    required this.importedCount,
    required this.duplicateCount,
    required this.errorCount,
    required this.errors,
  });

  final int importedCount;
  final int duplicateCount;
  final int errorCount;
  final List<String> errors;
}

class AppController extends ChangeNotifier {
  AppController({
    required this.localStorage,
    required this.cloudflareService,
    required this.syncManager,
  });

  final LocalStorageService localStorage;
  final CloudflareService cloudflareService;
  final SyncManager syncManager;
  final Uuid _uuid = const Uuid();

  List<AppUser> _users = [];
  List<GasType> _gasTypes = [];
  List<Customer> _customers = [];
  List<Cylinder> _cylinders = [];
  List<CylinderTransaction> _transactions = [];

  AppUser? _currentUser;
  bool _isDarkMode = false;
  bool _isInitialized = false;
  Timer? _realtimeDebounce;

  // Getters
  bool get isInitialized => _isInitialized;
  AppUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser?.isAdmin == true;
  bool get isDarkMode => _isDarkMode;

  bool get isOnline => syncManager.isOnline;
  bool get isSyncing => syncManager.isSyncing;
  bool get isCloudConnected => cloudflareService.isConfigured;
  bool get isRealtimeConnected => cloudflareService.isRealtimeConnected;
  int get pendingSyncCount => localStorage.pendingSyncCount;
  DateTime? get lastSyncAt => localStorage.lastSyncAt;
  String? get lastSyncError => syncManager.lastError;
  String get cloudflareApiUrl => localStorage.cloudflareApiUrl;

  List<AppUser> get users => List.unmodifiable(_users);
  List<GasType> get gasTypes => List.unmodifiable(_gasTypes);
  List<Customer> get customers => List.unmodifiable(_customers);
  List<Cylinder> get cylinders => List.unmodifiable(_cylinders);
  List<CylinderTransaction> get transactions => List.unmodifiable(_transactions);

  // Live Warehouse Summary Counters
  int get warehouseFullCount => _cylinders
      .where(
        (c) =>
            c.locationType == CylinderLocationType.warehouse &&
            c.status == CylinderStatus.full,
      )
      .length;

  int get warehouseEmptyCount => _cylinders
      .where(
        (c) =>
            c.locationType == CylinderLocationType.warehouse &&
            c.status == CylinderStatus.empty,
      )
      .length;

  int get customerCustodyCount => _cylinders
      .where((c) => c.status == CylinderStatus.customerCustody)
      .length;

  int get vehicleCylinderCount => _cylinders
      .where((c) => c.locationType == CylinderLocationType.vehicle)
      .length;

  int get currentUserVehicleCount => _currentUser == null
      ? 0
      : _cylinders
          .where(
            (c) =>
                c.locationType == CylinderLocationType.vehicle &&
                c.holderUserId == _currentUser!.id,
          )
          .length;

  int get todayTransactionCount =>
      _transactions.where((t) => DateFormatter.isToday(t.clientTimestamp)).length;

  List<GasStockSummary> get gasStockSummaries {
    final map = <String, List<Cylinder>>{};
    for (final g in _gasTypes) {
      map[g.name] = [];
    }
    for (final c in _cylinders) {
      map.putIfAbsent(c.gasType, () => []).add(c);
    }

    final summaries = map.entries.map((entry) {
      final list = entry.value;
      return GasStockSummary(
        gasType: entry.key,
        warehouseFull: list
            .where(
              (c) =>
                  c.locationType == CylinderLocationType.warehouse &&
                  c.status == CylinderStatus.full,
            )
            .length,
        warehouseEmpty: list
            .where(
              (c) =>
                  c.locationType == CylinderLocationType.warehouse &&
                  c.status == CylinderStatus.empty,
            )
            .length,
        inVehicle: list
            .where((c) => c.locationType == CylinderLocationType.vehicle)
            .length,
        atCustomers: list
            .where((c) => c.status == CylinderStatus.customerCustody)
            .length,
      );
    }).toList();

    summaries.sort((a, b) => b.total.compareTo(a.total));
    return summaries;
  }

  List<EmployeeDailyStat> get todayEmployeeStats {
    final todayTxs =
        _transactions.where((t) => DateFormatter.isToday(t.clientTimestamp));
    final grouped = <String, List<CylinderTransaction>>{};
    for (final tx in todayTxs) {
      grouped.putIfAbsent(tx.userId, () => []).add(tx);
    }

    final stats = grouped.entries.map((entry) {
      final list = entry.value;
      return EmployeeDailyStat(
        userId: entry.key,
        userName: list.first.userName,
        totalOperations: list.length,
        deliveries: list
            .where(
              (t) =>
                  t.actionType == TransactionActionType.customerDelivery ||
                  t.actionType == TransactionActionType.customerDeliveryEmpty,
            )
            .length,
        returns: list
            .where(
              (t) =>
                  t.actionType == TransactionActionType.customerReturnVehicle ||
                  t.actionType ==
                      TransactionActionType.customerReturnWarehouse ||
                  t.actionType ==
                      TransactionActionType.customerReturnFullVehicle ||
                  t.actionType ==
                      TransactionActionType.customerReturnFullWarehouse,
            )
            .length,
        warehouseEntries: list
            .where(
              (t) =>
                  t.actionType == TransactionActionType.warehouseInFull ||
                  t.actionType == TransactionActionType.warehouseInEmpty,
            )
            .length,
        refills: list
            .where((t) => t.actionType == TransactionActionType.refillComplete)
            .length,
        registrations: list
            .where((t) => t.actionType == TransactionActionType.register)
            .length,
      );
    }).toList();

    stats.sort((a, b) => b.totalOperations.compareTo(a.totalOperations));
    return stats;
  }

  // ---------------------------------------------------------------------------
  // Lifecycle & Initialization
  // ---------------------------------------------------------------------------
  Future<void> initialize({
    String? customHivePath,
    bool autoConnectCloud = true,
  }) async {
    await localStorage.init(customPath: customHivePath);
    _isDarkMode = localStorage.isDarkMode;
    _reloadFromLocal();

    final savedUserId = localStorage.currentUserId;
    if (savedUserId != null) {
      _currentUser = _findUserById(savedUserId);
    }

    if (autoConnectCloud && localStorage.isCloudSyncEnabled) {
      final url = localStorage.cloudflareApiUrl;
      final token = localStorage.cloudflareAuthToken;
      if (url.isNotEmpty) {
        try {
          await cloudflareService.configure(
            baseUrl: url,
            authToken: token,
            enabled: true,
          );
          if (cloudflareService.hasAuthToken) {
            _startRealtime();
          }
        } catch (_) {
          // Stay operational in offline-first mode
        }
      }
    }

    await syncManager.startMonitoring(
      onConnectivityOrSyncChanged: () {
        _reloadFromLocal();
        notifyListeners();
      },
    );

    _isInitialized = true;
    notifyListeners();

    if (autoConnectCloud &&
        cloudflareService.isConfigured &&
        cloudflareService.hasAuthToken &&
        syncManager.isOnline) {
      unawaited(syncNow());
    }
  }

  void _reloadFromLocal() {
    _users = localStorage.getUsers();
    _gasTypes = localStorage.getGasTypes();
    _customers = localStorage.getCustomers();
    _cylinders = localStorage.getCylinders();
    _transactions = localStorage.getTransactions();
    if (_currentUser != null) {
      _currentUser = _findUserById(_currentUser!.id) ?? _currentUser;
    }
  }

  void _startRealtime() {
    cloudflareService.connectRealtime(
      onChange: () {
        _realtimeDebounce?.cancel();
        _realtimeDebounce = Timer(const Duration(milliseconds: 600), () {
          unawaited(syncNow());
        });
      },
    );
  }

  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    await localStorage.setDarkMode(_isDarkMode);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Authentication (Cloudflare Workers HMAC-SHA256 Auth + Offline Local Fallback)
  // ---------------------------------------------------------------------------
  Future<String?> login({
    required String identifier,
    required String pinOrPassword,
  }) async {
    final cleanId = identifier.trim().toLowerCase();
    final cleanPin = pinOrPassword.trim();

    if (cleanId.isEmpty || cleanPin.isEmpty) {
      return 'Lütfen ad-soyad / kullanıcı adı ve şifre/PIN bilgilerini girin.';
    }

    // 1. When online & Cloudflare is active, verify against Cloudflare Workers + D1
    if (cloudflareService.isConfigured && syncManager.isOnline) {
      try {
        final result = await cloudflareService.login(
          identifier: cleanId,
          pin: cleanPin,
        );
        await localStorage.saveUser(result.user);
        await localStorage.setCloudflareAuthToken(result.token);
        _reloadFromLocal();
        _currentUser = result.user;
        await localStorage.setCurrentUserId(result.user.id);
        _startRealtime();
        notifyListeners();
        unawaited(syncNow());
        return null;
      } on CloudflareException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 400) {
          return e.message;
        }
        // Network/5xx error -> gracefully fall through to offline local cache
      } catch (_) {
        // Offline / unreachable -> fall through to local cached credentials
      }
    }

    // 2. Offline fallback against locally cached Hive profiles
    final match = _users.cast<AppUser?>().firstWhere(
      (u) {
        if (u == null) return false;
        final matchesId = u.username.toLowerCase() == cleanId ||
            u.fullName.toLowerCase() == cleanId ||
            (u.email?.toLowerCase() == cleanId);
        return matchesId && u.pinCode == cleanPin;
      },
      orElse: () => null,
    );

    if (match == null) {
      return 'Kullanıcı adı/ad-soyad veya PIN hatalı.';
    }

    _currentUser = match;
    await localStorage.setCurrentUserId(match.id);
    notifyListeners();
    return null;
  }

  Future<void> logout() async {
    _currentUser = null;
    await localStorage.setCurrentUserId(null);
    await localStorage.setCloudflareAuthToken(null);
    cloudflareService.setAuthToken(null);
    await cloudflareService.disconnectRealtime();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cloudflare Workers Runtime Connection Settings
  // ---------------------------------------------------------------------------
  Future<CloudflareHealthResult> testCloudflareConnection(String url) {
    return cloudflareService.checkHealth(url);
  }

  Future<SyncReport> configureCloudflare({required String url}) async {
    await localStorage.saveCloudflareConfig(url: url, enabled: true);
    await cloudflareService.configure(
      baseUrl: url,
      authToken: localStorage.cloudflareAuthToken,
      enabled: true,
    );

    // If user is already logged in locally without a Cloudflare Bearer token, obtain one now
    if (!cloudflareService.hasAuthToken &&
        _currentUser != null &&
        _currentUser!.pinCode.isNotEmpty) {
      try {
        final loginRes = await cloudflareService.login(
          identifier: _currentUser!.username,
          pin: _currentUser!.pinCode,
        );
        await localStorage.setCloudflareAuthToken(loginRes.token);
      } catch (_) {}
    }

    if (cloudflareService.hasAuthToken) {
      _startRealtime();
    }
    notifyListeners();
    return syncNow();
  }

  Future<void> disconnectCloudflare() async {
    await localStorage.disableCloudSync();
    await cloudflareService.disconnect();
    notifyListeners();
  }

  Future<SyncReport> syncNow() async {
    // Auto-authenticate if online and we have a logged-in user without a token yet
    if (cloudflareService.isConfigured &&
        !cloudflareService.hasAuthToken &&
        syncManager.isOnline &&
        _currentUser != null &&
        _currentUser!.pinCode.isNotEmpty) {
      try {
        final res = await cloudflareService.login(
          identifier: _currentUser!.username,
          pin: _currentUser!.pinCode,
        );
        await localStorage.setCloudflareAuthToken(res.token);
        _startRealtime();
      } catch (_) {}
    }

    final report = await syncManager.syncNow(
      onProgress: () {
        _reloadFromLocal();
        notifyListeners();
      },
    );
    _reloadFromLocal();
    notifyListeners();
    return report;
  }

  // ---------------------------------------------------------------------------
  // Lookups & Helpers
  // ---------------------------------------------------------------------------
  Cylinder? findCylinderByRawQr(String rawQrValue) {
    final normalized = QrParser.normalizeRaw(rawQrValue);
    if (normalized.isEmpty) return null;
    for (final c in _cylinders) {
      if (c.rawQrValue == normalized) return c;
    }
    return null;
  }

  Cylinder? findCylinderById(String id) {
    for (final c in _cylinders) {
      if (c.id == id) return c;
    }
    return null;
  }

  Customer? findCustomerById(String? id) {
    if (id == null) return null;
    for (final c in _customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  AppUser? _findUserById(String? id) {
    if (id == null) return null;
    for (final u in _users) {
      if (u.id == id) return u;
    }
    return null;
  }

  GasType? findGasTypeByName(String name) {
    for (final g in _gasTypes) {
      if (g.name.toLowerCase() == name.toLowerCase()) return g;
    }
    return null;
  }

  String describeCylinderLocation(Cylinder cylinder) {
    switch (cylinder.locationType) {
      case CylinderLocationType.warehouse:
        return 'Ana Depo';
      case CylinderLocationType.customer:
        final customer = findCustomerById(cylinder.customerId);
        return customer != null ? customer.name : 'Müşteride (Bilinmiyor)';
      case CylinderLocationType.vehicle:
        final holder = _findUserById(cylinder.holderUserId);
        if (holder == null) return 'Araçta';
        final plate =
            holder.vehiclePlate != null && holder.vehiclePlate!.isNotEmpty
                ? ' (${holder.vehiclePlate})'
                : '';
        return 'Araçta - ${holder.fullName}$plate';
    }
  }

  List<Cylinder> cylindersForCustomer(String customerId) {
    return _cylinders
        .where(
          (c) =>
              c.status == CylinderStatus.customerCustody &&
              c.customerId == customerId,
        )
        .toList();
  }

  List<CylinderTransaction> transactionsForCylinder(String cylinderId) {
    return _transactions.where((t) => t.cylinderId == cylinderId).toList();
  }

  // ---------------------------------------------------------------------------
  // 1. First Scan Quick Registration ("Yeni Tüp Tanımla")
  // ---------------------------------------------------------------------------
  Future<Cylinder> registerNewCylinder({
    required String rawQrValue,
    required String gasType,
    required int volumeLiters,
    CylinderStatus initialStatus = CylinderStatus.empty,
    String? notes,
  }) async {
    final user = _requireUser();
    final normalizedQr = QrParser.normalizeRaw(rawQrValue);
    final existing = findCylinderByRawQr(normalizedQr);
    if (existing != null) return existing;

    final now = DateTime.now();
    final cylinder = Cylinder(
      id: _uuid.v4(),
      rawQrValue: normalizedQr,
      serialNumber: QrParser.extractDisplaySerial(normalizedQr),
      gasType: gasType,
      volumeLiters: volumeLiters,
      status: initialStatus == CylinderStatus.customerCustody
          ? CylinderStatus.full
          : initialStatus,
      locationType: CylinderLocationType.warehouse,
      lastUpdatedBy: user.id,
      lastUpdatedByName: user.fullName,
      lastTransactionAt: now,
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      createdAt: now,
    );

    final tx = CylinderTransaction(
      id: _uuid.v4(),
      cylinderId: cylinder.id,
      rawQrValue: cylinder.rawQrValue,
      actionType: TransactionActionType.register,
      previousStatus: null,
      newStatus: cylinder.status.dbValue,
      previousLocation: null,
      newLocation: cylinder.locationType.dbValue,
      userId: user.id,
      userName: user.fullName,
      notes: notes?.trim().isNotEmpty == true
          ? notes!.trim()
          : 'İlk okutmada sisteme tanımlandı ($gasType ${volumeLiters}L)',
      clientTimestamp: now,
      isSynced: false,
    );

    await _persistCylinderAndTransaction(cylinder, tx);
    return cylinder;
  }

  // ---------------------------------------------------------------------------
  // 2. Handheld Operation 1: Depoya Giriş (Tüp Ekleme - Dolu / Boş)
  // ---------------------------------------------------------------------------
  Future<int> warehouseEntry({
    required List<Cylinder> targets,
    required bool isFull,
    String? notes,
  }) async {
    final user = _requireUser();
    final batchId = targets.length > 1 ? _uuid.v4() : null;
    final now = DateTime.now();

    for (final cylinder in targets) {
      final prevCustomer = findCustomerById(cylinder.customerId);
      final updated = cylinder.copyWith(
        status: isFull ? CylinderStatus.full : CylinderStatus.empty,
        locationType: CylinderLocationType.warehouse,
        clearCustomerId: true,
        clearHolderUserId: true,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );

      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: isFull
            ? TransactionActionType.warehouseInFull
            : TransactionActionType.warehouseInEmpty,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        customerId: prevCustomer?.id,
        customerName: prevCustomer?.name,
        userId: user.id,
        userName: user.fullName,
        notes: notes?.trim().isNotEmpty == true
            ? notes!.trim()
            : (isFull ? 'Depoya dolu giriş yapıldı' : 'Depoya boş giriş yapıldı'),
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );

      await _persistCylinderAndTransaction(updated, tx, triggerSync: false);
    }

    _reloadFromLocal();
    notifyListeners();
    _triggerBackgroundSync();
    return targets.length;
  }

  // ---------------------------------------------------------------------------
  // 3. Handheld Operation 2: Müşteriye Teslim / Depodan Çıkış (Tüp Çıkarma)
  // ---------------------------------------------------------------------------
  Future<int> deliverToCustomer({
    required List<Cylinder> targets,
    required Customer customer,
    String? notes,
  }) async {
    final user = _requireUser();
    final batchId = targets.length > 1 ? _uuid.v4() : null;
    final now = DateTime.now();

    for (final cylinder in targets) {
      final updated = cylinder.copyWith(
        status: CylinderStatus.customerCustody,
        locationType: CylinderLocationType.customer,
        customerId: customer.id,
        clearHolderUserId: true,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );

      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: TransactionActionType.customerDelivery,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        customerId: customer.id,
        customerName: customer.name,
        userId: user.id,
        userName: user.fullName,
        notes: notes?.trim().isNotEmpty == true
            ? notes!.trim()
            : '${customer.name} zimmetine teslim edildi',
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );

      await _persistCylinderAndTransaction(updated, tx, triggerSync: false);
    }

    _reloadFromLocal();
    notifyListeners();
    _triggerBackgroundSync();
    return targets.length;
  }

  // ---------------------------------------------------------------------------
  // 3b. Combined Customer Delivery & Exchange Slip
  //     (Dolu Verilen, Boş Verilen, Dolu Alınan, Boş Alınan)
  // ---------------------------------------------------------------------------
  Future<int> processCustomerExchange({
    required Customer customer,
    List<Cylinder> fullGiven = const [],
    List<Cylinder> emptyGiven = const [],
    List<Cylinder> fullReceived = const [],
    List<Cylinder> emptyReceived = const [],
    bool receiveToVehicle = true,
    String? notes,
  }) async {
    final user = _requireUser();
    final total = fullGiven.length +
        emptyGiven.length +
        fullReceived.length +
        emptyReceived.length;
    if (total == 0) return 0;

    final batchId = _uuid.v4();
    final now = DateTime.now();
    final cleanNote = notes?.trim() ?? '';

    // 1. Dolu Verilen -> Müşteride Zimmetli
    for (final cylinder in fullGiven) {
      final updated = cylinder.copyWith(
        status: CylinderStatus.customerCustody,
        locationType: CylinderLocationType.customer,
        customerId: customer.id,
        clearHolderUserId: true,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );
      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: TransactionActionType.customerDelivery,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        customerId: customer.id,
        customerName: customer.name,
        userId: user.id,
        userName: user.fullName,
        notes: cleanNote.isNotEmpty
            ? 'Dolu Verilen • $cleanNote'
            : '${customer.name} — Dolu verilen teslimat',
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );
      await _persistCylinderAndTransaction(
        updated,
        tx,
        triggerSync: false,
        reloadAfter: false,
      );
    }

    // 2. Boş Verilen -> Müşteride Zimmetli (Boş teslim)
    for (final cylinder in emptyGiven) {
      final updated = cylinder.copyWith(
        status: CylinderStatus.customerCustody,
        locationType: CylinderLocationType.customer,
        customerId: customer.id,
        clearHolderUserId: true,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );
      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: TransactionActionType.customerDeliveryEmpty,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        customerId: customer.id,
        customerName: customer.name,
        userId: user.id,
        userName: user.fullName,
        notes: cleanNote.isNotEmpty
            ? 'Boş Verilen • $cleanNote'
            : '${customer.name} — Boş verilen teslimat',
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );
      await _persistCylinderAndTransaction(
        updated,
        tx,
        triggerSync: false,
        reloadAfter: false,
      );
    }

    // 3. Dolu Alınan -> Müşteriden düşülür, Dolu olarak Araca veya Depoya alınır
    for (final cylinder in fullReceived) {
      final updated = cylinder.copyWith(
        status: CylinderStatus.full,
        locationType: receiveToVehicle
            ? CylinderLocationType.vehicle
            : CylinderLocationType.warehouse,
        clearCustomerId: true,
        holderUserId: receiveToVehicle ? user.id : null,
        clearHolderUserId: !receiveToVehicle,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );
      final defaultNote = receiveToVehicle
          ? '${customer.name} — Dolu alınan (${user.vehiclePlate ?? user.fullName} aracına)'
          : '${customer.name} — Dolu alınan (doğrudan depoya)';
      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: receiveToVehicle
            ? TransactionActionType.customerReturnFullVehicle
            : TransactionActionType.customerReturnFullWarehouse,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        customerId: customer.id,
        customerName: customer.name,
        userId: user.id,
        userName: user.fullName,
        notes: cleanNote.isNotEmpty ? 'Dolu Alınan • $cleanNote' : defaultNote,
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );
      await _persistCylinderAndTransaction(
        updated,
        tx,
        triggerSync: false,
        reloadAfter: false,
      );
    }

    // 4. Boş Alınan -> Müşteriden düşülür, Boş olarak Araca veya Depoya alınır
    for (final cylinder in emptyReceived) {
      final updated = cylinder.copyWith(
        status: CylinderStatus.empty,
        locationType: receiveToVehicle
            ? CylinderLocationType.vehicle
            : CylinderLocationType.warehouse,
        clearCustomerId: true,
        holderUserId: receiveToVehicle ? user.id : null,
        clearHolderUserId: !receiveToVehicle,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );
      final defaultNote = receiveToVehicle
          ? '${customer.name} — Boş alınan (${user.vehiclePlate ?? user.fullName} aracına)'
          : '${customer.name} — Boş alınan (doğrudan depoya)';
      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: receiveToVehicle
            ? TransactionActionType.customerReturnVehicle
            : TransactionActionType.customerReturnWarehouse,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        customerId: customer.id,
        customerName: customer.name,
        userId: user.id,
        userName: user.fullName,
        notes: cleanNote.isNotEmpty ? 'Boş Alınan • $cleanNote' : defaultNote,
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );
      await _persistCylinderAndTransaction(
        updated,
        tx,
        triggerSync: false,
        reloadAfter: false,
      );
    }

    _reloadFromLocal();
    notifyListeners();
    _triggerBackgroundSync();
    return total;
  }

  // ---------------------------------------------------------------------------
  // 4. Handheld Operation 3: Müşteriden Boş İade Alma (Araca veya Depoya)
  // ---------------------------------------------------------------------------
  Future<int> returnEmptyFromCustomer({
    required List<Cylinder> targets,
    required bool toVehicle,
    String? notes,
  }) async {
    final user = _requireUser();
    final batchId = targets.length > 1 ? _uuid.v4() : null;
    final now = DateTime.now();

    for (final cylinder in targets) {
      final prevCustomer = findCustomerById(cylinder.customerId);
      final updated = cylinder.copyWith(
        status: CylinderStatus.empty,
        locationType: toVehicle
            ? CylinderLocationType.vehicle
            : CylinderLocationType.warehouse,
        clearCustomerId: true,
        holderUserId: toVehicle ? user.id : null,
        clearHolderUserId: !toVehicle,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );

      final defaultNote = toVehicle
          ? 'Müşteriden boş iade alındı (${user.vehiclePlate ?? user.fullName} aracına)'
          : 'Müşteriden boş iade doğrudan depoya alındı';

      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: toVehicle
            ? TransactionActionType.customerReturnVehicle
            : TransactionActionType.customerReturnWarehouse,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        customerId: prevCustomer?.id,
        customerName: prevCustomer?.name,
        userId: user.id,
        userName: user.fullName,
        notes: notes?.trim().isNotEmpty == true ? notes!.trim() : defaultNote,
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );

      await _persistCylinderAndTransaction(updated, tx, triggerSync: false);
    }

    _reloadFromLocal();
    notifyListeners();
    _triggerBackgroundSync();
    return targets.length;
  }

  // ---------------------------------------------------------------------------
  // 5. Handheld Operation 4: Dolum Güncelleme (Boş -> Dolu)
  // ---------------------------------------------------------------------------
  Future<int> markRefillComplete({
    required List<Cylinder> targets,
    String? notes,
  }) async {
    final user = _requireUser();
    final batchId = targets.length > 1 ? _uuid.v4() : null;
    final now = DateTime.now();

    for (final cylinder in targets) {
      final updated = cylinder.copyWith(
        status: CylinderStatus.full,
        locationType: CylinderLocationType.warehouse,
        clearCustomerId: true,
        clearHolderUserId: true,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
      );

      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: TransactionActionType.refillComplete,
        previousStatus: cylinder.status.dbValue,
        newStatus: updated.status.dbValue,
        previousLocation: cylinder.locationType.dbValue,
        newLocation: updated.locationType.dbValue,
        userId: user.id,
        userName: user.fullName,
        notes: notes?.trim().isNotEmpty == true
            ? notes!.trim()
            : 'Dolum tamamlandı (Boş → Dolu)',
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );

      await _persistCylinderAndTransaction(updated, tx, triggerSync: false);
    }

    _reloadFromLocal();
    notifyListeners();
    _triggerBackgroundSync();
    return targets.length;
  }

  // ---------------------------------------------------------------------------
  // Admin Features: Customer, Gas Type, CSV Bulk Cylinder Import
  // ---------------------------------------------------------------------------
  Future<Customer> addCustomer({
    required String name,
    String? taxNumber,
    String? contactPerson,
    String? phone,
    String? address,
    String? city,
    String? notes,
  }) async {
    final user = _requireUser();
    final customer = Customer(
      id: _uuid.v4(),
      name: name.trim(),
      taxNumber: taxNumber?.trim().isEmpty == true ? null : taxNumber?.trim(),
      contactPerson:
          contactPerson?.trim().isEmpty == true ? null : contactPerson?.trim(),
      phone: phone?.trim().isEmpty == true ? null : phone?.trim(),
      address: address?.trim().isEmpty == true ? null : address?.trim(),
      city: city?.trim().isEmpty == true ? null : city?.trim(),
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      createdBy: user.id,
      createdAt: DateTime.now(),
    );

    await localStorage.saveCustomer(customer);
    await localStorage.enqueueSync(
      SyncQueueItem(
        id: _uuid.v4(),
        entityType: SyncEntityType.customer,
        entityId: customer.id,
        payload: customer.toMap(),
        createdAt: DateTime.now(),
      ),
    );

    _reloadFromLocal();
    notifyListeners();
    _triggerBackgroundSync();
    return customer;
  }

  Future<GasType> addGasType({
    required String name,
    required String code,
    required String colorHex,
    List<int> defaultVolumes = const [10, 40, 50],
  }) async {
    _requireUser();
    final gasType = GasType(
      id: _uuid.v4(),
      name: name.trim(),
      code: code.trim().toUpperCase(),
      colorHex: colorHex,
      defaultVolumes: defaultVolumes.isEmpty ? const [10, 40, 50] : defaultVolumes,
    );

    await localStorage.saveGasType(gasType);
    await localStorage.enqueueSync(
      SyncQueueItem(
        id: _uuid.v4(),
        entityType: SyncEntityType.gasType,
        entityId: gasType.id,
        payload: gasType.toMap(),
        createdAt: DateTime.now(),
      ),
    );

    _reloadFromLocal();
    notifyListeners();
    _triggerBackgroundSync();
    return gasType;
  }

  Future<CsvImportResult> importCylindersFromCsv(String csvContent) async {
    final user = _requireUser();
    final cleaned = csvContent.replaceAll('\uFEFF', '').trim();
    if (cleaned.isEmpty) {
      return const CsvImportResult(
        importedCount: 0,
        duplicateCount: 0,
        errorCount: 1,
        errors: ['CSV içeriği boş.'],
      );
    }

    final rows = csv.decode(cleaned);
    if (rows.isEmpty) {
      return const CsvImportResult(
        importedCount: 0,
        duplicateCount: 0,
        errorCount: 1,
        errors: ['CSV satırı okunamadı.'],
      );
    }

    var qrIdx = 0;
    var gasIdx = 1;
    var volIdx = 2;
    var statusIdx = 3;
    var serialIdx = 4;
    var notesIdx = 5;
    var startRow = 0;

    final firstRowLower =
        rows.first.map((cell) => cell.toString().trim().toLowerCase()).toList();
    final hasHeader = firstRowLower.any(
      (h) =>
          h.contains('qr') ||
          h.contains('gas') ||
          h.contains('gaz') ||
          h.contains('hacim') ||
          h.contains('volume') ||
          h.contains('seri'),
    );

    if (hasHeader) {
      startRow = 1;
      qrIdx = _findColumnIndex(
        firstRowLower,
        ['raw_qr_value', 'raw_qr', 'qr_value', 'qr_kod', 'qr', 'barkod', 'kod'],
        fallback: 0,
      );
      gasIdx = _findColumnIndex(
        firstRowLower,
        ['gas_type', 'gaz_turu', 'gaz_cinsi', 'gaz'],
        fallback: 1,
      );
      volIdx = _findColumnIndex(
        firstRowLower,
        ['volume_liters', 'volume', 'hacim', 'litre', 'lt'],
        fallback: 2,
      );
      statusIdx = _findColumnIndex(
        firstRowLower,
        ['status', 'durum'],
        fallback: 3,
      );
      serialIdx = _findColumnIndex(
        firstRowLower,
        ['serial_number', 'seri_no', 'seri'],
        fallback: -1,
      );
      notesIdx = _findColumnIndex(
        firstRowLower,
        ['notes', 'not', 'aciklama'],
        fallback: -1,
      );
    }

    var imported = 0;
    var duplicates = 0;
    var errorCount = 0;
    final errors = <String>[];
    final batchId = _uuid.v4();
    final now = DateTime.now();

    for (var i = startRow; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((c) => c.toString().trim().isEmpty)) continue;

      String cellAt(int index) {
        if (index < 0 || index >= row.length) return '';
        return row[index].toString().trim();
      }

      final rawQr = QrParser.normalizeRaw(cellAt(qrIdx));
      if (rawQr.isEmpty) {
        errorCount++;
        errors.add('Satır ${i + 1}: QR değeri boş.');
        continue;
      }

      if (findCylinderByRawQr(rawQr) != null) {
        duplicates++;
        continue;
      }

      final gasName = cellAt(gasIdx).isEmpty ? 'Oksijen' : cellAt(gasIdx);
      final volumeParsed = int.tryParse(
        cellAt(volIdx).replaceAll(RegExp(r'[^0-9]'), ''),
      );
      final volume = (volumeParsed != null && volumeParsed > 0)
          ? volumeParsed
          : 50;

      final rawStatus = cellAt(statusIdx).toLowerCase();
      final status = (rawStatus == 'full' || rawStatus == 'dolu')
          ? CylinderStatus.full
          : CylinderStatus.empty;

      final serial = cellAt(serialIdx).isNotEmpty
          ? cellAt(serialIdx)
          : QrParser.extractDisplaySerial(rawQr);
      final note = cellAt(notesIdx);

      if (findGasTypeByName(gasName) == null) {
        final newGas = GasType(
          id: _uuid.v4(),
          name: gasName,
          code: gasName.length >= 2
              ? gasName.substring(0, 2).toUpperCase()
              : gasName.toUpperCase(),
          colorHex: '#0277BD',
        );
        await localStorage.saveGasType(newGas);
        await localStorage.enqueueSync(
          SyncQueueItem(
            id: _uuid.v4(),
            entityType: SyncEntityType.gasType,
            entityId: newGas.id,
            payload: newGas.toMap(),
            createdAt: now,
          ),
        );
        _gasTypes = localStorage.getGasTypes();
      }

      final cylinder = Cylinder(
        id: _uuid.v4(),
        rawQrValue: rawQr,
        serialNumber: serial,
        gasType: gasName,
        volumeLiters: volume,
        status: status,
        locationType: CylinderLocationType.warehouse,
        lastUpdatedBy: user.id,
        lastUpdatedByName: user.fullName,
        lastTransactionAt: now,
        notes: note.isEmpty ? null : note,
        createdAt: now,
      );

      final tx = CylinderTransaction(
        id: _uuid.v4(),
        cylinderId: cylinder.id,
        rawQrValue: cylinder.rawQrValue,
        actionType: TransactionActionType.register,
        previousStatus: null,
        newStatus: cylinder.status.dbValue,
        previousLocation: null,
        newLocation: cylinder.locationType.dbValue,
        userId: user.id,
        userName: user.fullName,
        notes: note.isEmpty ? 'CSV toplu içe aktarma' : 'CSV: $note',
        batchId: batchId,
        clientTimestamp: now,
        isSynced: false,
      );

      await _persistCylinderAndTransaction(
        cylinder,
        tx,
        triggerSync: false,
        reloadAfter: false,
      );
      _cylinders.insert(0, cylinder);
      imported++;
    }

    _reloadFromLocal();
    notifyListeners();
    if (imported > 0) {
      _triggerBackgroundSync();
    }

    return CsvImportResult(
      importedCount: imported,
      duplicateCount: duplicates,
      errorCount: errorCount,
      errors: errors,
    );
  }

  int _findColumnIndex(
    List<String> headers,
    List<String> aliases, {
    required int fallback,
  }) {
    for (final alias in aliases) {
      final exact = headers.indexOf(alias);
      if (exact != -1) return exact;
    }
    for (var i = 0; i < headers.length; i++) {
      for (final alias in aliases) {
        if (headers[i].contains(alias)) return i;
      }
    }
    return fallback;
  }

  // ---------------------------------------------------------------------------
  // Internal Persistence + Offline Queue Helper
  // ---------------------------------------------------------------------------
  Future<void> _persistCylinderAndTransaction(
    Cylinder cylinder,
    CylinderTransaction tx, {
    bool triggerSync = true,
    bool reloadAfter = true,
  }) async {
    await localStorage.saveCylinder(cylinder);
    await localStorage.saveTransaction(tx);

    final now = DateTime.now();
    await localStorage.enqueueSync(
      SyncQueueItem(
        id: _uuid.v4(),
        entityType: SyncEntityType.cylinder,
        entityId: cylinder.id,
        payload: cylinder.toMap(),
        createdAt: now,
      ),
    );
    await localStorage.enqueueSync(
      SyncQueueItem(
        id: _uuid.v4(),
        entityType: SyncEntityType.transaction,
        entityId: tx.id,
        payload: tx.toRemoteMap(),
        createdAt: now.add(const Duration(milliseconds: 1)),
      ),
    );

    if (reloadAfter) {
      _reloadFromLocal();
      notifyListeners();
    }

    if (triggerSync) {
      _triggerBackgroundSync();
    }
  }

  void _triggerBackgroundSync() {
    if (cloudflareService.isConfigured && syncManager.isOnline) {
      unawaited(syncNow());
    }
  }

  AppUser _requireUser() {
    final user = _currentUser;
    if (user == null) {
      throw StateError('İşlem yapabilmek için oturum açmanız gerekir.');
    }
    return user;
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    syncManager.dispose();
    cloudflareService.dispose();
    super.dispose();
  }
}
