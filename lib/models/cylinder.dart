import '../core/utils/qr_parser.dart';

enum CylinderStatus {
  full,
  empty,
  customerCustody;

  String get dbValue => switch (this) {
        CylinderStatus.full => 'full',
        CylinderStatus.empty => 'empty',
        CylinderStatus.customerCustody => 'customer_custody',
      };

  String get label => switch (this) {
        CylinderStatus.full => 'Dolu',
        CylinderStatus.empty => 'Boş',
        CylinderStatus.customerCustody => 'Müşteride Zimmetli',
      };

  static CylinderStatus fromString(String? value) {
    switch (value) {
      case 'full':
        return CylinderStatus.full;
      case 'customer_custody':
        return CylinderStatus.customerCustody;
      case 'empty':
      default:
        return CylinderStatus.empty;
    }
  }
}

enum CylinderLocationType {
  warehouse,
  customer,
  vehicle;

  String get dbValue => name;

  String get label => switch (this) {
        CylinderLocationType.warehouse => 'Ana Depo',
        CylinderLocationType.customer => 'Müşteri',
        CylinderLocationType.vehicle => 'Çalışan Aracı',
      };

  static CylinderLocationType fromString(String? value) {
    switch (value) {
      case 'customer':
        return CylinderLocationType.customer;
      case 'vehicle':
        return CylinderLocationType.vehicle;
      case 'warehouse':
      default:
        return CylinderLocationType.warehouse;
    }
  }
}

class Cylinder {
  const Cylinder({
    required this.id,
    required this.rawQrValue,
    required this.gasType,
    required this.volumeLiters,
    required this.status,
    required this.locationType,
    this.serialNumber,
    this.customerId,
    this.holderUserId,
    this.lastUpdatedBy,
    this.lastUpdatedByName,
    required this.lastTransactionAt,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final String rawQrValue;
  final String? serialNumber;
  final String gasType;
  final int volumeLiters;
  final CylinderStatus status;
  final CylinderLocationType locationType;
  final String? customerId;
  final String? holderUserId;
  final String? lastUpdatedBy;
  final String? lastUpdatedByName;
  final DateTime lastTransactionAt;
  final String? notes;
  final DateTime createdAt;

  String get displayCode {
    if (serialNumber != null && serialNumber!.trim().isNotEmpty) {
      return serialNumber!.trim();
    }
    return QrParser.extractDisplaySerial(rawQrValue);
  }

  Cylinder copyWith({
    String? serialNumber,
    String? gasType,
    int? volumeLiters,
    CylinderStatus? status,
    CylinderLocationType? locationType,
    String? customerId,
    bool clearCustomerId = false,
    String? holderUserId,
    bool clearHolderUserId = false,
    String? lastUpdatedBy,
    String? lastUpdatedByName,
    DateTime? lastTransactionAt,
    String? notes,
  }) {
    return Cylinder(
      id: id,
      rawQrValue: rawQrValue,
      serialNumber: serialNumber ?? this.serialNumber,
      gasType: gasType ?? this.gasType,
      volumeLiters: volumeLiters ?? this.volumeLiters,
      status: status ?? this.status,
      locationType: locationType ?? this.locationType,
      customerId: clearCustomerId ? null : (customerId ?? this.customerId),
      holderUserId:
          clearHolderUserId ? null : (holderUserId ?? this.holderUserId),
      lastUpdatedBy: lastUpdatedBy ?? this.lastUpdatedBy,
      lastUpdatedByName: lastUpdatedByName ?? this.lastUpdatedByName,
      lastTransactionAt: lastTransactionAt ?? this.lastTransactionAt,
      notes: notes ?? this.notes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'raw_qr_value': rawQrValue,
        'serial_number': serialNumber ?? displayCode,
        'gas_type': gasType,
        'volume_liters': volumeLiters,
        'status': status.dbValue,
        'location_type': locationType.dbValue,
        'customer_id': customerId,
        'holder_user_id': holderUserId,
        'last_updated_by': lastUpdatedBy,
        'last_updated_by_name': lastUpdatedByName,
        'last_transaction_at': lastTransactionAt.toUtc().toIso8601String(),
        'notes': notes,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory Cylinder.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    return Cylinder(
      id: map['id'].toString(),
      rawQrValue: (map['raw_qr_value'] ?? '').toString(),
      serialNumber: map['serial_number']?.toString(),
      gasType: (map['gas_type'] ?? 'Oksijen').toString(),
      volumeLiters: int.tryParse((map['volume_liters'] ?? '50').toString()) ?? 50,
      status: CylinderStatus.fromString(map['status']?.toString()),
      locationType:
          CylinderLocationType.fromString(map['location_type']?.toString()),
      customerId: map['customer_id']?.toString(),
      holderUserId: map['holder_user_id']?.toString(),
      lastUpdatedBy: map['last_updated_by']?.toString(),
      lastUpdatedByName: map['last_updated_by_name']?.toString(),
      lastTransactionAt:
          DateTime.tryParse((map['last_transaction_at'] ?? '').toString())
                  ?.toLocal() ??
              now,
      notes: map['notes']?.toString(),
      createdAt:
          DateTime.tryParse((map['created_at'] ?? '').toString())?.toLocal() ??
              now,
    );
  }
}
