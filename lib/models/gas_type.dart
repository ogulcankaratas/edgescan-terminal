import 'package:material_ui/material_ui.dart';

class GasType {
  const GasType({
    required this.id,
    required this.name,
    required this.code,
    required this.colorHex,
    this.defaultVolumes = const [10, 20, 40, 50],
    this.isActive = true,
  });

  final String id;
  final String name;
  final String code;
  final String colorHex;
  final List<int> defaultVolumes;
  final bool isActive;

  Color get color {
    final cleaned = colorHex.replaceAll('#', '');
    final value = int.tryParse(
      cleaned.length == 6 ? 'FF$cleaned' : cleaned,
      radix: 16,
    );
    return Color(value ?? 0xFF1565C0);
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'code': code,
        'color_hex': colorHex,
        'default_volumes': defaultVolumes,
        'is_active': isActive,
      };

  factory GasType.fromMap(Map<String, dynamic> map) {
    final rawVolumes = map['default_volumes'];
    final volumes = <int>[];
    if (rawVolumes is List) {
      for (final item in rawVolumes) {
        final parsed = int.tryParse(item.toString());
        if (parsed != null && parsed > 0) volumes.add(parsed);
      }
    }
    return GasType(
      id: map['id'].toString(),
      name: (map['name'] ?? '').toString(),
      code: (map['code'] ?? '').toString(),
      colorHex: (map['color_hex'] ?? '#1565C0').toString(),
      defaultVolumes: volumes.isEmpty ? const [10, 40, 50] : volumes,
      isActive: map['is_active'] != false,
    );
  }
}
