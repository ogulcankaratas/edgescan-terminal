enum TransactionActionType {
  register,
  warehouseInFull,
  warehouseInEmpty,
  customerDelivery,
  customerDeliveryEmpty,
  customerReturnVehicle,
  customerReturnWarehouse,
  customerReturnFullVehicle,
  customerReturnFullWarehouse,
  refillComplete;

  String get dbValue => switch (this) {
        TransactionActionType.register => 'register',
        TransactionActionType.warehouseInFull => 'warehouse_in_full',
        TransactionActionType.warehouseInEmpty => 'warehouse_in_empty',
        TransactionActionType.customerDelivery => 'customer_delivery',
        TransactionActionType.customerDeliveryEmpty =>
          'customer_delivery_empty',
        TransactionActionType.customerReturnVehicle =>
          'customer_return_vehicle',
        TransactionActionType.customerReturnWarehouse =>
          'customer_return_warehouse',
        TransactionActionType.customerReturnFullVehicle =>
          'customer_return_full_vehicle',
        TransactionActionType.customerReturnFullWarehouse =>
          'customer_return_full_warehouse',
        TransactionActionType.refillComplete => 'refill_complete',
      };

  String get label => switch (this) {
        TransactionActionType.register => 'Yeni Tüp Tanımlama',
        TransactionActionType.warehouseInFull => 'Depoya Giriş (Dolu)',
        TransactionActionType.warehouseInEmpty => 'Depoya Giriş (Boş)',
        TransactionActionType.customerDelivery =>
          'Müşteriye Teslim (Dolu Verilen)',
        TransactionActionType.customerDeliveryEmpty =>
          'Müşteriye Teslim (Boş Verilen)',
        TransactionActionType.customerReturnVehicle =>
          'Müşteriden Boş Alınan (Araca)',
        TransactionActionType.customerReturnWarehouse =>
          'Müşteriden Boş Alınan (Depoya)',
        TransactionActionType.customerReturnFullVehicle =>
          'Müşteriden Dolu Alınan (Araca)',
        TransactionActionType.customerReturnFullWarehouse =>
          'Müşteriden Dolu Alınan (Depoya)',
        TransactionActionType.refillComplete => 'Dolum Güncelleme (Dolu)',
      };

  String get shortLabel => switch (this) {
        TransactionActionType.register => 'Yeni Kayıt',
        TransactionActionType.warehouseInFull => 'Depo Giriş (Dolu)',
        TransactionActionType.warehouseInEmpty => 'Depo Giriş (Boş)',
        TransactionActionType.customerDelivery => 'Dolu Verilen',
        TransactionActionType.customerDeliveryEmpty => 'Boş Verilen',
        TransactionActionType.customerReturnVehicle => 'Boş Alınan (Araç)',
        TransactionActionType.customerReturnWarehouse => 'Boş Alınan (Depo)',
        TransactionActionType.customerReturnFullVehicle => 'Dolu Alınan (Araç)',
        TransactionActionType.customerReturnFullWarehouse =>
          'Dolu Alınan (Depo)',
        TransactionActionType.refillComplete => 'Dolum',
      };

  static TransactionActionType fromString(String? value) {
    switch (value) {
      case 'register':
        return TransactionActionType.register;
      case 'warehouse_in_full':
        return TransactionActionType.warehouseInFull;
      case 'warehouse_in_empty':
        return TransactionActionType.warehouseInEmpty;
      case 'customer_delivery':
        return TransactionActionType.customerDelivery;
      case 'customer_delivery_empty':
        return TransactionActionType.customerDeliveryEmpty;
      case 'customer_return_vehicle':
        return TransactionActionType.customerReturnVehicle;
      case 'customer_return_warehouse':
        return TransactionActionType.customerReturnWarehouse;
      case 'customer_return_full_vehicle':
        return TransactionActionType.customerReturnFullVehicle;
      case 'customer_return_full_warehouse':
        return TransactionActionType.customerReturnFullWarehouse;
      case 'refill_complete':
        return TransactionActionType.refillComplete;
      default:
        return TransactionActionType.register;
    }
  }
}

class CylinderTransaction {
  const CylinderTransaction({
    required this.id,
    required this.cylinderId,
    required this.rawQrValue,
    required this.actionType,
    this.previousStatus,
    required this.newStatus,
    this.previousLocation,
    required this.newLocation,
    this.customerId,
    this.customerName,
    required this.userId,
    required this.userName,
    this.notes,
    this.batchId,
    required this.clientTimestamp,
    this.isSynced = false,
  });

  final String id;
  final String cylinderId;
  final String rawQrValue;
  final TransactionActionType actionType;
  final String? previousStatus;
  final String newStatus;
  final String? previousLocation;
  final String newLocation;
  final String? customerId;
  final String? customerName;
  final String userId;
  final String userName;
  final String? notes;
  final String? batchId;
  final DateTime clientTimestamp;
  final bool isSynced;

  CylinderTransaction copyWith({bool? isSynced}) {
    return CylinderTransaction(
      id: id,
      cylinderId: cylinderId,
      rawQrValue: rawQrValue,
      actionType: actionType,
      previousStatus: previousStatus,
      newStatus: newStatus,
      previousLocation: previousLocation,
      newLocation: newLocation,
      customerId: customerId,
      customerName: customerName,
      userId: userId,
      userName: userName,
      notes: notes,
      batchId: batchId,
      clientTimestamp: clientTimestamp,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  /// Map formatted for remote Cloudflare D1 `transactions` table
  Map<String, dynamic> toRemoteMap() => {
        'id': id,
        'cylinder_id': cylinderId,
        'raw_qr_value': rawQrValue,
        'action_type': actionType.dbValue,
        'previous_status': previousStatus,
        'new_status': newStatus,
        'previous_location': previousLocation,
        'new_location': newLocation,
        'customer_id': customerId,
        'customer_name': customerName,
        'user_id': userId,
        'user_name': userName,
        'notes': notes,
        'batch_id': batchId,
        'client_timestamp': clientTimestamp.toUtc().toIso8601String(),
      };

  /// Map formatted for local Hive storage (includes local sync flag)
  Map<String, dynamic> toLocalMap() => {
        ...toRemoteMap(),
        'is_synced': isSynced,
      };

  factory CylinderTransaction.fromMap(
    Map<String, dynamic> map, {
    bool defaultSynced = true,
  }) {
    return CylinderTransaction(
      id: map['id'].toString(),
      cylinderId: (map['cylinder_id'] ?? '').toString(),
      rawQrValue: (map['raw_qr_value'] ?? '').toString(),
      actionType:
          TransactionActionType.fromString(map['action_type']?.toString()),
      previousStatus: map['previous_status']?.toString(),
      newStatus: (map['new_status'] ?? '').toString(),
      previousLocation: map['previous_location']?.toString(),
      newLocation: (map['new_location'] ?? '').toString(),
      customerId: map['customer_id']?.toString(),
      customerName: map['customer_name']?.toString(),
      userId: (map['user_id'] ?? '').toString(),
      userName: (map['user_name'] ?? '').toString(),
      notes: map['notes']?.toString(),
      batchId: map['batch_id']?.toString(),
      clientTimestamp:
          DateTime.tryParse((map['client_timestamp'] ?? '').toString())
                  ?.toLocal() ??
              DateTime.now(),
      isSynced: map.containsKey('is_synced')
          ? map['is_synced'] == true
          : defaultSynced,
    );
  }
}
