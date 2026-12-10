enum SyncEntityType {
  gasType,
  customer,
  cylinder,
  transaction;

  int get priority => switch (this) {
        SyncEntityType.gasType => 1,
        SyncEntityType.customer => 2,
        SyncEntityType.cylinder => 3,
        SyncEntityType.transaction => 4,
      };

  static SyncEntityType fromString(String? value) {
    return SyncEntityType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SyncEntityType.transaction,
    );
  }
}

class SyncQueueItem {
  const SyncQueueItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.payload,
    required this.createdAt,
    this.retryCount = 0,
    this.lastError,
  });

  final String id;
  final SyncEntityType entityType;
  final String entityId;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int retryCount;
  final String? lastError;

  SyncQueueItem copyWith({
    int? retryCount,
    String? lastError,
  }) {
    return SyncQueueItem(
      id: id,
      entityType: entityType,
      entityId: entityId,
      payload: payload,
      createdAt: createdAt,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'entity_type': entityType.name,
        'entity_id': entityId,
        'payload': payload,
        'created_at': createdAt.toUtc().toIso8601String(),
        'retry_count': retryCount,
        'last_error': lastError,
      };

  factory SyncQueueItem.fromMap(Map<String, dynamic> map) {
    return SyncQueueItem(
      id: map['id'].toString(),
      entityType: SyncEntityType.fromString(map['entity_type']?.toString()),
      entityId: (map['entity_id'] ?? '').toString(),
      payload: Map<String, dynamic>.from(map['payload'] as Map),
      createdAt:
          DateTime.tryParse((map['created_at'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      retryCount: int.tryParse((map['retry_count'] ?? '0').toString()) ?? 0,
      lastError: map['last_error']?.toString(),
    );
  }
}
