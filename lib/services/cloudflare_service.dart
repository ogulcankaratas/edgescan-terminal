import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/app_user.dart';
import '../models/customer.dart';
import '../models/cylinder.dart';
import '../models/cylinder_transaction.dart';
import '../models/gas_type.dart';
import '../models/sync_queue_item.dart';

class CloudflareSnapshot {
  const CloudflareSnapshot({
    required this.users,
    required this.gasTypes,
    required this.customers,
    required this.cylinders,
    required this.transactions,
  });

  final List<AppUser> users;
  final List<GasType> gasTypes;
  final List<Customer> customers;
  final List<Cylinder> cylinders;
  final List<CylinderTransaction> transactions;
}

class CloudflareLoginResult {
  const CloudflareLoginResult({
    required this.user,
    required this.token,
  });

  final AppUser user;
  final String token;
}

class CloudflareHealthResult {
  const CloudflareHealthResult({
    required this.ok,
    required this.cylindersCount,
    required this.platform,
    this.error,
  });

  final bool ok;
  final int cylindersCount;
  final String platform;
  final String? error;
}

class CloudflareException implements Exception {
  const CloudflareException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Cloudflare Workers + D1 + Durable Objects (WebSocket Hibernation) client.
class CloudflareService {
  CloudflareService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;
  String? _baseUrl;
  String? _authToken;
  bool _enabled = false;

  WebSocketChannel? _wsChannel;
  StreamSubscription<dynamic>? _wsSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _realtimeActive = false;
  void Function()? _onRealtimeChange;

  bool get isConfigured =>
      _enabled && _baseUrl != null && _baseUrl!.isNotEmpty;
  bool get hasAuthToken => _authToken != null && _authToken!.isNotEmpty;
  bool get isRealtimeConnected => _realtimeActive;
  String? get baseUrl => _baseUrl;
  String? get authToken => _authToken;

  Future<bool> configure({
    required String baseUrl,
    String? authToken,
    bool enabled = true,
  }) async {
    final cleaned = _normalizeBaseUrl(baseUrl);
    if (!enabled || cleaned.isEmpty) {
      await disconnect();
      return false;
    }

    if (!cleaned.startsWith('http://') && !cleaned.startsWith('https://')) {
      throw const FormatException(
        'Cloudflare Worker URL http:// veya https:// ile başlamalıdır.',
      );
    }

    _baseUrl = cleaned;
    _authToken = authToken?.trim().isEmpty == true ? null : authToken?.trim();
    _enabled = true;
    return true;
  }

  void setAuthToken(String? token) {
    _authToken = token?.trim().isEmpty == true ? null : token?.trim();
  }

  Future<void> disconnect() async {
    await disconnectRealtime();
    _enabled = false;
    _baseUrl = null;
    _authToken = null;
  }

  Future<CloudflareHealthResult> checkHealth([String? overrideUrl]) async {
    final target = _normalizeBaseUrl(overrideUrl ?? _baseUrl ?? '');
    if (target.isEmpty) {
      return const CloudflareHealthResult(
        ok: false,
        cylindersCount: 0,
        platform: '',
        error: 'Worker URL boş.',
      );
    }

    try {
      final response = await _http
          .get(Uri.parse('$target/api/health'))
          .timeout(const Duration(seconds: 10));
      final body = _decodeJson(response.body);
      if (response.statusCode == 200 && body['ok'] == true) {
        return CloudflareHealthResult(
          ok: true,
          cylindersCount: int.tryParse('${body['cylinders'] ?? 0}') ?? 0,
          platform: (body['platform'] ?? 'cloudflare').toString(),
        );
      }
      return CloudflareHealthResult(
        ok: false,
        cylindersCount: 0,
        platform: '',
        error: (body['error'] ?? 'HTTP ${response.statusCode}').toString(),
      );
    } catch (e) {
      return CloudflareHealthResult(
        ok: false,
        cylindersCount: 0,
        platform: '',
        error: e.toString(),
      );
    }
  }

  Future<CloudflareLoginResult> login({
    required String identifier,
    required String pin,
  }) async {
    final base = _requireBaseUrl();
    final response = await _http
        .post(
          Uri.parse('$base/api/auth/login'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'identifier': identifier.trim(),
            'pin': pin.trim(),
          }),
        )
        .timeout(const Duration(seconds: 12));

    final body = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw CloudflareException(
        (body['error'] ?? 'Giriş başarısız (${response.statusCode})').toString(),
        statusCode: response.statusCode,
      );
    }

    final token = (body['token'] ?? '').toString();
    final userMap = Map<String, dynamic>.from(body['user'] as Map);
    // Preserve entered PIN locally for seamless basement/offline re-auth
    userMap['pin_code'] = pin.trim();
    _authToken = token;

    return CloudflareLoginResult(
      user: AppUser.fromMap(userMap),
      token: token,
    );
  }

  Future<List<String>> pushSyncItems(List<SyncQueueItem> items) async {
    if (items.isEmpty) return const [];
    final base = _requireBaseUrl();
    final token = _requireToken();

    final response = await _http
        .post(
          Uri.parse('$base/api/sync/push'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'items': items
                .map(
                  (e) => {
                    'id': e.id,
                    'entity_type': e.entityType.name,
                    'entity_id': e.entityId,
                    'payload': e.payload,
                  },
                )
                .toList(),
          }),
        )
        .timeout(const Duration(seconds: 20));

    final body = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw CloudflareException(
        (body['error'] ?? 'Senkronizasyon hatası (${response.statusCode})')
            .toString(),
        statusCode: response.statusCode,
      );
    }

    final rawIds = body['synced_ids'];
    if (rawIds is List) {
      return rawIds.map((e) => e.toString()).toList();
    }
    return items.map((e) => e.id).toList();
  }

  Future<CloudflareSnapshot> pullAll() async {
    final base = _requireBaseUrl();
    final token = _requireToken();

    final response = await _http
        .get(
          Uri.parse('$base/api/sync/pull'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 15));

    final body = _decodeJson(response.body);
    if (response.statusCode != 200) {
      throw CloudflareException(
        (body['error'] ?? 'Veri çekme hatası (${response.statusCode})')
            .toString(),
        statusCode: response.statusCode,
      );
    }

    return CloudflareSnapshot(
      users: _parseList(body['users'])
          .map((m) => AppUser.fromMap(m))
          .toList(),
      gasTypes: _parseList(body['gas_types'])
          .map((m) => GasType.fromMap(m))
          .toList(),
      customers: _parseList(body['customers'])
          .map((m) => Customer.fromMap(m))
          .toList(),
      cylinders: _parseList(body['cylinders'])
          .map((m) => Cylinder.fromMap(m))
          .toList(),
      transactions: _parseList(body['transactions'])
          .map((m) => CylinderTransaction.fromMap(m, defaultSynced: true))
          .toList(),
    );
  }

  /// Connects to the Cloudflare Durable Object `SyncHub` over WebSocket.
  void connectRealtime({required void Function() onChange}) {
    _onRealtimeChange = onChange;
    if (!isConfigured || !hasAuthToken) return;

    _openWebSocket();
  }

  void _openWebSocket() {
    _cleanupSocket();
    final base = _baseUrl;
    final token = _authToken;
    if (!_enabled || base == null || token == null) return;

    try {
      final httpUri = Uri.parse('$base/api/realtime');
      final wsScheme = httpUri.scheme == 'https' ? 'wss' : 'ws';
      final wsUri = httpUri.replace(
        scheme: wsScheme,
        queryParameters: {'token': token},
      );

      final channel = WebSocketChannel.connect(wsUri);
      _wsChannel = channel;
      _realtimeActive = true;

      _wsSub = channel.stream.listen(
        (message) {
          if (message is String) {
            try {
              final data = jsonDecode(message);
              if (data is Map && data['type'] == 'sync_required') {
                _onRealtimeChange?.call();
              }
            } catch (_) {}
          }
        },
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
        cancelOnError: true,
      );

      _pingTimer = Timer.periodic(const Duration(seconds: 45), (_) {
        try {
          _wsChannel?.sink.add('ping');
        } catch (_) {}
      });
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _realtimeActive = false;
    _pingTimer?.cancel();
    _pingTimer = null;
    if (!_enabled || !hasAuthToken || _onRealtimeChange == null) return;

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 6), () {
      if (_enabled && hasAuthToken && _onRealtimeChange != null) {
        _openWebSocket();
      }
    });
  }

  void _cleanupSocket() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _wsSub?.cancel();
    _wsSub = null;
    try {
      _wsChannel?.sink.close();
    } catch (_) {}
    _wsChannel = null;
    _realtimeActive = false;
  }

  Future<void> disconnectRealtime() async {
    _onRealtimeChange = null;
    _cleanupSocket();
  }

  void dispose() {
    _cleanupSocket();
    _http.close();
  }

  String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  String _requireBaseUrl() {
    if (!isConfigured || _baseUrl == null) {
      throw const CloudflareException('Cloudflare bağlantısı etkin değil.');
    }
    return _baseUrl!;
  }

  String _requireToken() {
    if (!hasAuthToken || _authToken == null) {
      throw const CloudflareException(
        'Oturum anahtarı eksik. Lütfen yeniden giriş yapın.',
        statusCode: 401,
      );
    }
    return _authToken!;
  }

  Map<String, dynamic> _decodeJson(String raw) {
    if (raw.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return {'error': raw};
    }
  }

  List<Map<String, dynamic>> _parseList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
