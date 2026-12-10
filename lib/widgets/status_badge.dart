import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../models/cylinder.dart';

class CylinderStatusBadge extends StatelessWidget {
  const CylinderStatusBadge({
    super.key,
    required this.status,
    this.locationType,
    this.large = false,
  });

  final CylinderStatus status;
  final CylinderLocationType? locationType;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData icon, String label) = switch (status) {
      CylinderStatus.full => locationType == CylinderLocationType.vehicle
          ? (
              AppColors.statusFull,
              AppColors.statusFullBg,
              Icons.local_shipping_rounded,
              'DOLU • ARAÇTA',
            )
          : (
              AppColors.statusFull,
              AppColors.statusFullBg,
              Icons.check_circle_rounded,
              'DOLU',
            ),
      CylinderStatus.empty => locationType == CylinderLocationType.vehicle
          ? (
              AppColors.statusVehicle,
              AppColors.statusVehicleBg,
              Icons.local_shipping_rounded,
              'BOŞ • ARAÇTA',
            )
          : (
              AppColors.statusEmpty,
              AppColors.statusEmptyBg,
              Icons.battery_alert_rounded,
              'BOŞ',
            ),
      CylinderStatus.customerCustody => (
          AppColors.statusCustomer,
          AppColors.statusCustomerBg,
          Icons.assignment_ind_rounded,
          'MÜŞTERİDE ZİMMETLİ',
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 14 : 10,
        vertical: large ? 8 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(large ? 12 : 8),
        border: Border.all(color: fg.withValues(alpha: 0.35), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: large ? 18 : 14, color: fg),
          SizedBox(width: large ? 6 : 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: large ? 13 : 11,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class GasTypePill extends StatelessWidget {
  const GasTypePill({
    super.key,
    required this.gasType,
    required this.volumeLiters,
    this.color = AppColors.primary,
  });

  final String gasType;
  final int volumeLiters;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$gasType • ${volumeLiters}L',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
