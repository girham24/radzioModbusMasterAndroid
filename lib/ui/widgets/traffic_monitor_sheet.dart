import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/traffic_logger.dart';
import '../theme.dart';

/// Communication Traffic Monitor displaying live raw Tx/Rx hex frames with CRC/MBAP status.
Future<void> showTrafficMonitorSheet({
  required BuildContext context,
  required List<TrafficLogEntry> entries,
  required bool paused,
  required VoidCallback onTogglePause,
  required VoidCallback onClear,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.72,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                const Text(
                  'Traffic Monitor (Tx/Rx Hex)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                IconButton(
                  tooltip: paused ? 'Lanjutkan Log' : 'Jeda Log',
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  onPressed: () {
                    onTogglePause();
                    Navigator.pop(ctx);
                  },
                ),
                IconButton(
                  tooltip: 'Copy Semua',
                  icon: const Icon(Icons.copy),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: TrafficExporter.buildTextDump(entries)),
                    );
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Log trafik disalin ke clipboard.')),
                      );
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Export .txt & Share',
                  icon: const Icon(Icons.share),
                  onPressed: () async {
                    await TrafficExporter.exportAndShare(entries);
                  },
                ),
                IconButton(
                  tooltip: 'Clear Log',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    onClear();
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Theme.of(ctx).dividerColor),
          Expanded(
            child: entries.isEmpty
                ? const Center(child: Text('Belum ada frame Tx/Rx terekam.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final e = entries[i];
                      final color = e.isTx
                          ? Colors.lightBlueAccent
                          : (e.valid == false ? Colors.redAccent : Colors.greenAccent);
                      return Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: color.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          e.formattedLine,
                          style: AppTheme.monoStyle.copyWith(fontSize: 11, color: color),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}
