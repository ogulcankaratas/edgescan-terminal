class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.taxNumber,
    this.contactPerson,
    this.phone,
    this.address,
    this.city,
    this.notes,
    this.isActive = true,
    this.createdBy,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String? taxNumber;
  final String? contactPerson;
  final String? phone;
  final String? address;
  final String? city;
  final String? notes;
  final bool isActive;
  final String? createdBy;
  final DateTime createdAt;

  Customer copyWith({
    String? name,
    String? taxNumber,
    String? contactPerson,
    String? phone,
    String? address,
    String? city,
    String? notes,
    bool? isActive,
  }) {
    return Customer(
      id: id,
      name: name ?? this.name,
      taxNumber: taxNumber ?? this.taxNumber,
      contactPerson: contactPerson ?? this.contactPerson,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      city: city ?? this.city,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'tax_number': taxNumber,
        'contact_person': contactPerson,
        'phone': phone,
        'address': address,
        'city': city,
        'notes': notes,
        'is_active': isActive,
        'created_by': createdBy,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory Customer.fromMap(Map<String, dynamic> map) {
    return Customer(
      id: map['id'].toString(),
      name: (map['name'] ?? '').toString(),
      taxNumber: map['tax_number']?.toString(),
      contactPerson: map['contact_person']?.toString(),
      phone: map['phone']?.toString(),
      address: map['address']?.toString(),
      city: map['city']?.toString(),
      notes: map['notes']?.toString(),
      isActive: map['is_active'] != false,
      createdBy: map['created_by']?.toString(),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString())
              ?.toLocal() ??
          DateTime.now(),
    );
  }
}
