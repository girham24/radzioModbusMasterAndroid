import 'package:flutter/material.dart';
import '../../state/app_models.dart';
import '../theme.dart';

/// Classic 2-row sunken status bar matching Radzio! Modbus Master Simulator:
/// Row 1: Polls : 0 | OK : 0 | Errors : 0 | (status / exception message)
/// Row 2: (connection summary) | Tx : 0 B 0.000 KB/s | Rx : 0 B 0.000 KB/s | Requests : 0
class RadzioStatusBar extends StatelessWidget {
  const RadzioStatusBar({
    super.key,
    required this.state,
    required this.dark,
    required this.onTapConnection,
    required this.onResetStats,
  });

  final AppState state;
  final bool dark;
  final VoidCallback onTapConnection;
  final VoidCallback onResetStats;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? const Color(0xFF232A34) : AppTheme.winBg;
    final fg = dark ? Colors.white : AppTheme.winText;
    final errColor = state.errCount > 0 ? Colors.red.shade700 : fg;

    return Container(
      color: bg,
      padding: const EdgeInsets.fromLTRB(2, 3, 2, 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _panel(
                flex: 2,
                text: 'Polls : ${state.txCount}',
                fg: fg,
                onTap: onResetStats,
              ),
              const SizedBox(width: 2),
              _panel(
                flex: 2,
                text: 'OK : ${state.rxCount}',
                fg: state.rxCount > 0 && !dark ? const Color(0xFF006B1B) : fg,
              ),
              const SizedBox(width: 2),
              _panel(
                flex: 2,
                text: 'Errors : ${state.errCount}',
                fg: dark && state.errCount > 0 ? Colors.redAccent : errColor,
              ),
              const SizedBox(width: 2),
              _panel(
                flex: 4,
                text: state.lastExceptionLabel ?? state.statusMessage,
                fg: state.lastExceptionLabel != null
                    ? (dark ? Colors.redAccent : Colors.red.shade800)
                    : fg,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              _panel(
                flex: 3,
                text: state.connected ? state.profile.summary : 'Disconnected',
                fg: state.connected
                    ? (dark ? Colors.greenAccent : const Color(0xFF006B1B))
                    : fg,
                onTap: onTapConnection,
              ),
              const SizedBox(width: 2),
              _panel(
                flex: 3,
                text: 'Tx : ${state.txBytes} B   ${state.txKbps.toStringAsFixed(3)} KB/s',
                fg: fg,
                mono: true,
              ),
              const SizedBox(width: 2),
              _panel(
                flex: 3,
                text: 'Rx : ${state.rxBytes} B   ${state.rxKbps.toStringAsFixed(3)} KB/s',
                fg: fg,
                mono: true,
              ),
              const SizedBox(width: 2),
              _panel(
                flex: 2,
                text: 'Requests : ${state.txCount}',
                fg: fg,
                mono: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _panel({
    required int flex,
    required String text,
    required Color fg,
    bool mono = false,
    VoidCallback? onTap,
  }) {
    final child = Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.centerLeft,
      decoration: AppTheme.sunkenBox(
        color: dark ? const Color(0xFF1D232B) : AppTheme.winBg,
        dark: dark,
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: mono
            ? AppTheme.monoStyle.copyWith(fontSize: 10.5, color: fg)
            : AppTheme.uiText(size: 10.5, color: fg),
      ),
    );

    if (onTap == null) return Expanded(flex: flex, child: child);
    return Expanded(
      flex: flex,
      child: InkWell(onTap: onTap, child: child),
    );
  }
}
