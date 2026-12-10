import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../state/app_controller.dart';

class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({
    super.key,
    required this.controller,
    required this.onTapSettings,
  });

  final AppController controller;
  final VoidCallback onTapSettings;

  @override
  Widget build(BuildContext context) {
    final isConnected = controller.isCloudConnected;
    final isOnline = controller.isOnline;
    final pending = controller.pendingSyncCount;
    final isSyncing = controller.isSyncing;
    final isRealtime = controller.isRealtimeConnected;

    final Color color;
    final IconData icon;
    final String text;

    if (isSyncing) {
      color = AppColors.syncing;
      icon = Icons.sync_rounded;
      text = 'Cloudflare D1 ile senkronize ediliyor...';
    } else if (!isOnline) {
      color = AppColors.offline;
      icon = Icons.cloud_off_rounded;
      text = pending > 0
          ? 'Çevrimdışı Mod • $pending işlem kuyrukta bekliyor'
          : 'Çevrimdışı Mod • Okutmalar yerel kuyruğa alınır';
    } else if (!isConnected) {
      color = AppColors.statusVehicle;
      icon = Icons.storage_rounded;
      text = pending > 0
          ? 'Yerel Depo Modu • $pending kayıt buluta hazır'
          : 'Yerel Mod • Cloudflare bağlamak için dokunun';
    } else if (pending > 0) {
      color = AppColors.syncing;
      icon = Icons.cloud_upload_rounded;
      text = 'Cloudflare Çevrimiçi • $pending kayıt eşitleniyor';
    } else {
      color = AppColors.online;
      icon = Icons.cloud_done_rounded;
      text = isRealtime
          ? 'Cloudflare D1 + Canlı WebSocket • Tüm veriler güncel'
          : 'Cloudflare D1 Çevrimiçi • Tüm veriler güncel';
    }

    return Material(
      color: color.withValues(alpha: 0.12),
      child: InkWell(
        onTap: isConnected && isOnline && !isSyncing
            ? () => controller.syncNow()
            : onTapSettings,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            children: [
              if (isSyncing)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: color,
                  ),
                )
              else
                Icon(icon, size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isConnected && isOnline && !isSyncing)
                Text(
                  'Eşitle',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                )
              else if (!isConnected)
                Icon(Icons.tune_rounded, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
