import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../models/sync_queue_item.dart';
import 'cloudflare_service.dart';
import 'local_storage_service.dart';

class SyncReport {
  const SyncReport({
    required this.pushedCount,
    required this.failedCount,
    required this.pulledRemote,
    this.errorMessage,
  });

  final int pushedCount;
  final int failedCount;
  final bool pulledRemote;
  final String? errorMessage;
}

class SyncManager {
  SyncManager({
    required this.localStorage,
    required this.cloudflareService,
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  final LocalStorageService localStorage;
  final CloudflareService cloudflareService;
  final Connectivity _connectivity;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isOnline = true;
  bool _isSyncing = false;
  String? _lastError;

  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;
  String? get lastError => _lastError;

  Future<void> startMonitoring({
    required void Function() onConnectivityOrSyncChanged,
  }) async {
    try {
      final initial = await _connectivity.checkConnectivity();
      _isOnline = _hasNetwork(initial);
    } catch (_) {
      _isOnline = true;
      return;
    }

    _connectivitySub?.cancel();
    _connectivitySub = _connectivity.onConnectivityChanged.listen(
      (results) {
        final wasOffline = !_isOnline;
        _isOnline = _hasNetwork(results);
        onConnectivityOrSyncChanged();

        if (_isOnline &&
            cloudflareService.isConfigured &&
            cloudflareService.hasAuthToken &&
            (wasOffline || localStorage.pendingSyncCount > 0)) {
          syncNow(onProgress: onConnectivityOrSyncChanged);
        }
      },
      onError: (_) {},
    );
  }

  bool _hasNetwork(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<SyncReport> syncNow({
    void Function()? onProgress,
    bool pullAfterPush = true,
  }) async {
    if (_isSyncing) {
      return const SyncReport(
        pushedCount: 0,
        failedCount: 0,
        pulledRemote: false,
      );
    }

    if (!cloudflareService.isConfigured) {
      return const SyncReport(
        pushedCount: 0,
        failedCount: 0,
        pulledRemote: false,
        errorMessage: 'Cloudflare bulut senkronizasyonu kapalı (Yerel Mod).',
      );
    }

    if (!cloudflareService.hasAuthToken) {
      return SyncReport(
        pushedCount: 0,
        failedCount: localStorage.pendingSyncCount,
        pulledRemote: false,
        errorMessage: 'Cloudflare oturumu doğrulanmayı bekliyor.',
      );
    }

    if (!_isOnline) {
      return SyncReport(
        pushedCount: 0,
        failedCount: localStorage.pendingSyncCount,
        pulledRemote: false,
        errorMessage: 'İnternet bağlantısı yok. İşlemler kuyrukta bekliyor.',
      );
    }

    _isSyncing = true;
    _lastError = null;
    onProgress?.call();

    var pushed = 0;
    var failed = 0;
    var pulled = false;

    try {
      final queue = localStorage.getSyncQueue();
      if (queue.isNotEmpty) {
        try {
          final syncedIds = await cloudflareService.pushSyncItems(queue);
          final syncedSet = syncedIds.toSet();
          for (final item in queue) {
            if (syncedSet.contains(item.id)) {
              await localStorage.removeSyncItem(item.id);
              if (item.entityType == SyncEntityType.transaction) {
                await localStorage.markTransactionSynced(item.entityId);
              }
              pushed++;
            }
          }
        } catch (e) {
          failed = queue.length;
          _lastError = e.toString();
          for (final item in queue) {
            await localStorage.updateSyncItem(
              item.copyWith(
                retryCount: item.retryCount + 1,
                lastError: e.toString(),
              ),
            );
          }
        }
      }

      if (pullAfterPush && failed == 0) {
        final snapshot = await cloudflareService.pullAll();
        if (snapshot.users.isNotEmpty) {
          await localStorage.replaceUsers(snapshot.users);
        }
        if (snapshot.gasTypes.isNotEmpty) {
          await localStorage.saveGasTypes(snapshot.gasTypes);
        }
        if (snapshot.customers.isNotEmpty) {
          await localStorage.saveCustomers(snapshot.customers);
        }
        if (snapshot.cylinders.isNotEmpty) {
          await localStorage.saveCylinders(snapshot.cylinders);
        }
        if (snapshot.transactions.isNotEmpty) {
          await localStorage.saveTransactions(snapshot.transactions);
        }
        await localStorage.setLastSyncAt(DateTime.now());
        pulled = true;
      }
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _isSyncing = false;
      onProgress?.call();
    }

    return SyncReport(
      pushedCount: pushed,
      failedCount: failed,
      pulledRemote: pulled,
      errorMessage: _lastError,
    );
  }

  void dispose() {
    _connectivitySub?.cancel();
  }
}
