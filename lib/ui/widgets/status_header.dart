import 'package:flutter/material.dart';
import '../state/app_models.dart';
import '../ui/theme.dart';

/// Real-time Modbus Poll status bar showing Tx, Rx, Err, Exception badge, and connection info.
class StatusHeader extends StatelessWidget {
  const StatusHeader({
    super.key,
    required this.state,
    required this.onResetStats,
    required this.onOpenConnection,
  });

  final AppState state;
  final VoidCallback onResetStats;
  final VoidCallback onOpenConnection;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = state.connected
        ? (state.polling && !state.paused ? Colors.greenAccent : Colors.amberAccent)
        : scheme.outline;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                onTap: onOpenConnection,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: statusColor.withValues(alpha: 0.6)),
                    color: statusColor.withValues(alpha: 0.12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 8, color: statusColor),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          state.profile.summary,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _StatChip(label: 'Tx', value: state.txCount, color: Colors.lightBlueAccent),
              _StatChip(label: 'Rx', value: state.rxCount, color: Colors.greenAccent),
              _StatChip(
                label: 'Err',
                value: state.errCount,
                color: state.errCount > 0 ? Colors.redAccent : scheme.outline,
              ),
              if (state.lastExceptionLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    state.lastExceptionLabel!,
                    style: AppTheme.monoStyle.copyWith(
                      fontSize: 11,
                      color: Colors.redAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              InkWell(
                onTap: onResetStats,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.restart_alt, size: 16, color: scheme.outline),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            state.statusMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: RichText(
        text: TextSpan(
          style: AppTheme.monoStyle.copyWith(fontSize: 11),
          children: [
            TextSpan(text: '$label: ', style: TextStyle(color: color)),
            TextSpan(
              text: '$value',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
