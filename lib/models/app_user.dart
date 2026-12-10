enum UserRole {
  admin,
  staff;

  String get dbValue => name;

  String get label => switch (this) {
        UserRole.admin => 'Yönetici',
        UserRole.staff => 'Saha / Depo Çalışanı',
      };

  static UserRole fromString(String? value) {
    return value == 'admin' ? UserRole.admin : UserRole.staff;
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.username,
    required this.role,
    required this.pinCode,
    this.email,
    this.vehiclePlate,
    this.phone,
    this.isActive = true,
  });

  final String id;
  final String fullName;
  final String username;
  final String? email;
  final UserRole role;
  final String pinCode;
  final String? vehiclePlate;
  final String? phone;
  final bool isActive;

  bool get isAdmin => role == UserRole.admin;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'full_name': fullName,
        'username': username,
        'email': email,
        'role': role.dbValue,
        'pin_code': pinCode,
        'vehicle_plate': vehiclePlate,
        'phone': phone,
        'is_active': isActive,
      };

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      id: map['id'].toString(),
      fullName: (map['full_name'] ?? '').toString(),
      username: (map['username'] ?? '').toString(),
      email: map['email']?.toString(),
      role: UserRole.fromString(map['role']?.toString()),
      pinCode: (map['pin_code'] ?? '').toString(),
      vehiclePlate: map['vehicle_plate']?.toString(),
      phone: map['phone']?.toString(),
      isActive: map['is_active'] != false,
    );
  }
}
