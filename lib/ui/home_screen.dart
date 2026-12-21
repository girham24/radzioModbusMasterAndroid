import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/codec/data_types.dart';
import '../domain/codec/register_codec.dart';
import '../domain/codec/scaling.dart';
import '../protocol/addressing.dart';
import '../services/traffic_logger.dart';
import '../state/app_controller.dart';
import '../state/app_models.dart';
import 'theme.dart';
import 'widgets/bit_inspector_dialog.dart';
import 'widgets/connection_sheet.dart';
import 'widgets/definition_dialog.dart';
import 'widgets/radzio_grid.dart';
import 'widgets/radzio_panels.dart';
import 'widgets/radzio_status_bar.dart';
import 'widgets/radzio_widgets.dart';
import 'widgets/register_table.dart';
import 'widgets/traffic_monitor_sheet.dart';
import 'widgets/workspace_dialog.dart';
import 'widgets/write_dialog.dart';

/// Main screen modeled directly after Radzio! Modbus Master Simulator (Win32 classic UI).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final ctrl = ref.read(appControllerProvider.notifier);
    final activeTab = state.activeTab;
    final dark = state.darkMode;
    final docName = activeTab?.title ?? 'NONAME1';

    final chromeBg = dark ? const Color(0xFF232A34) : AppTheme.winBg;
    final textColor = dark ? Colors.white : AppTheme.winText;

    return Scaffold(
      backgroundColor: chromeBg,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Classic Title Bar: "Radzio! Modbus Master Simulator - [NONAME1]"
            Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: dark ? const Color(0xFF14191F) : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: dark ? const Color(0xFF3A4452) : const Color(0xFFDADADA),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E64D8), Color(0xFF0A246A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: Colors.black26),
                    ),
                    child: const Icon(Icons.public, size: 11, color: Colors.white),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Radzio! Modbus Master Simulator - [$docName]',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.uiText(
                        size: 12,
                        weight: FontWeight.w500,
                        color: textColor,
                      ),
                    ),
                  ),
                  // Quick compact LED badge showing connection state
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: state.connected
                          ? (state.polling && !state.paused
                              ? Colors.green
                              : Colors.orange)
                          : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),

            // 2. Classic Menu Bar: File | Edit | Connection | Setup | Window | Help
            Container(
              height: 24,
              color: chromeBg,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _menuButton(
                      label: 'File',
                      color: textColor,
                      items: [
                        const PopupMenuItem(value: 'new_tab', child: Text('New Window (Tab)')),
                        const PopupMenuItem(value: 'workspace', child: Text('Save / Load Workspace...')),
                        PopupMenuItem(
                          value: 'csv_toggle',
                          child: Text(
                            state.csvRecording
                                ? 'Stop CSV Log (${state.csvRowCount} rows)'
                                : 'Start CSV Logging',
                          ),
                        ),
                        const PopupMenuItem(value: 'csv_share', child: Text('Export / Share CSV')),
                        const PopupMenuItem(value: 'close_tab', child: Text('Close Current Tab')),
                      ],
                      onSelected: (v) => _handleMenu(context, ref, v),
                    ),
                    _menuButton(
                      label: 'Edit',
                      color: textColor,
                      items: const [
                        PopupMenuItem(value: 'copy_traffic', child: Text('Copy Traffic Log')),
                        PopupMenuItem(value: 'clear_traffic', child: Text('Clear Traffic Log')),
                        PopupMenuItem(value: 'reset_stats', child: Text('Reset Counters')),
                      ],
                      onSelected: (v) => _handleMenu(context, ref, v),
                    ),
                    _menuButton(
                      label: 'Connection',
                      color: textColor,
                      items: [
                        PopupMenuItem(
                          value: state.connected ? 'disconnect' : 'connect',
                          child: Text(state.connected ? 'Disconnect' : 'Connect'),
                        ),
                        const PopupMenuItem(value: 'settings', child: Text('Settings (TCP / USB Serial)...')),
                        const PopupMenuItem(value: 'read_once', child: Text('Read Once')),
                        PopupMenuItem(
                          value: state.polling ? 'stop_poll' : 'start_poll',
                          child: Text(state.polling ? 'Stop Polling' : 'Start Polling'),
                        ),
                        PopupMenuItem(
                          value: 'pause_poll',
                          enabled: state.polling,
                          child: Text(state.paused ? 'Resume Polling' : 'Pause Polling'),
                        ),
                      ],
                      onSelected: (v) => _handleMenu(context, ref, v),
                    ),
                    _menuButton(
                      label: 'Setup',
                      color: textColor,
                      items: [
                        const PopupMenuItem(value: 'definition', child: Text('Read/Write Definition...')),
                        PopupMenuItem(
                          value: 'toggle_addr',
                          child: Text(
                            'Addressing: ${activeTab?.addressingMode.label ?? "0-Based"} (Toggle)',
                          ),
                        ),
                        PopupMenuItem(
                          value: 'toggle_plc',
                          child: Text(
                            'PLC Notation: ${activeTab?.showPlcNotation == true ? "ON" : "OFF"}',
                          ),
                        ),
                        const PopupMenuItem(value: 'traffic', child: Text('Traffic Monitor (Tx/Rx Hex)...')),
                        PopupMenuItem(
                          value: 'wakelock',
                          child: Text('Keep Screen On: ${state.keepScreenOn ? "ON" : "OFF"}'),
                        ),
                        PopupMenuItem(
                          value: 'theme',
                          child: Text(state.darkMode ? 'Classic Radzio Light' : 'Dark Mode'),
                        ),
                      ],
                      onSelected: (v) => _handleMenu(context, ref, v),
                    ),
                    _menuButton(
                      label: 'Window',
                      color: textColor,
                      items: [
                        ...List.generate(
                          state.tabs.length,
                          (i) => PopupMenuItem(
                            value: 'tab_$i',
                            child: Text(
                              '${i == state.activeTabIndex ? "✓ " : "   "}${state.tabs[i].title}',
                            ),
                          ),
                        ),
                      ],
                      onSelected: (v) => _handleMenu(context, ref, v),
                    ),
                    _menuButton(
                      label: 'Help',
                      color: textColor,
                      items: const [
                        PopupMenuItem(value: 'about', child: Text('About & USB ATEN Guide')),
                      ],
                      onSelected: (v) => _handleMenu(context, ref, v),
                    ),
                  ],
                ),
              ),
            ),

            // 3. Classic Icon Toolbar (matching Radzio icon row!)
            Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: chromeBg,
                border: Border(
                  top: BorderSide(color: dark ? const Color(0xFF3A4452) : Colors.white),
                  bottom: BorderSide(color: dark ? const Color(0xFF14191F) : AppTheme.winBorderMid),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    RadzioToolbarButton(
                      icon: Icons.insert_drive_file_outlined,
                      tooltip: 'New Tab',
                      dark: dark,
                      onPressed: () => _handleMenu(context, ref, 'new_tab'),
                    ),
                    RadzioToolbarButton(
                      icon: Icons.folder_open_outlined,
                      tooltip: 'Workspace Save / Load',
                      dark: dark,
                      color: dark ? Colors.amberAccent : const Color(0xFFB38600),
                      onPressed: () => _handleMenu(context, ref, 'workspace'),
                    ),
                    RadzioToolbarDivider(dark: dark),
                    RadzioToolbarButton(
                      icon: Icons.content_cut,
                      tooltip: 'Clear Traffic Log',
                      dark: dark,
                      onPressed: state.trafficLogs.isEmpty ? null : ctrl.clearTraffic,
                    ),
                    RadzioToolbarButton(
                      icon: Icons.content_copy,
                      tooltip: 'Copy Traffic Log',
                      dark: dark,
                      onPressed: state.trafficLogs.isEmpty
                          ? null
                          : () => _handleMenu(context, ref, 'copy_traffic'),
                    ),
                    RadzioToolbarButton(
                      icon: Icons.monitor_heart_outlined,
                      tooltip: 'Traffic Monitor (Tx/Rx Hex)',
                      dark: dark,
                      onPressed: () => _handleMenu(context, ref, 'traffic'),
                    ),
                    RadzioToolbarDivider(dark: dark),
                    RadzioToolbarButton(
                      icon: Icons.bolt,
                      tooltip: 'Read Once',
                      dark: dark,
                      color: dark ? Colors.lightBlueAccent : const Color(0xFF0A3D91),
                      onPressed: state.connected ? ctrl.readOnceActiveTab : null,
                    ),
                    RadzioToolbarButton(
                      icon: Icons.tune,
                      tooltip: 'Read/Write Definition',
                      dark: dark,
                      color: dark ? Colors.white : const Color(0xFF0A3D91),
                      onPressed: activeTab == null
                          ? null
                          : () => _handleMenu(context, ref, 'definition'),
                    ),
                    RadzioToolbarButton(
                      icon: Icons.tab_outlined,
                      tooltip: 'Switch Tab / Window',
                      dark: dark,
                      color: dark ? Colors.white : const Color(0xFF0A3D91),
                      onPressed: () {
                        if (state.tabs.length > 1) {
                          ctrl.selectTab((state.activeTabIndex + 1) % state.tabs.length);
                        }
                      },
                    ),
                    RadzioToolbarDivider(dark: dark),
                    RadzioToolbarButton(
                      icon: Icons.power,
                      tooltip: 'Connect',
                      dark: dark,
                      color: state.connected
                          ? (dark ? const Color(0xFF55606E) : AppTheme.winDisabled)
                          : const Color(0xFF2B6CB0),
                      onPressed: state.connected || state.connecting ? null : ctrl.connect,
                    ),
                    RadzioToolbarButton(
                      icon: Icons.power_off,
                      tooltip: 'Disconnect',
                      dark: dark,
                      color: state.connected ? Colors.red.shade600 : null,
                      onPressed: state.connected ? ctrl.disconnect : null,
                    ),
                    RadzioToolbarButton(
                      icon: Icons.build_outlined,
                      tooltip: 'Connection Settings (TCP / USB Serial)',
                      dark: dark,
                      color: dark ? Colors.lightBlueAccent : const Color(0xFF5A7391),
                      onPressed: () => _openConnection(context, ref),
                    ),
                    RadzioToolbarDivider(dark: dark),
                    // Square raised Poll Start/Stop toggle box matching the square button in screenshot
                    Tooltip(
                      message: state.polling ? 'Stop Continuous Polling' : 'Start Continuous Polling',
                      child: InkWell(
                        onTap: state.connected
                            ? (state.polling ? ctrl.stopPolling : ctrl.startPolling)
                            : null,
                        child: Container(
                          width: 24,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: AppTheme.raisedBox(
                            color: state.polling
                                ? (state.paused ? Colors.amber.shade200 : Colors.green.shade300)
                                : chromeBg,
                            dark: dark,
                          ),
                          child: Icon(
                            state.polling ? Icons.stop : Icons.play_arrow,
                            size: 14,
                            color: state.connected
                                ? (dark ? Colors.black : Colors.black87)
                                : AppTheme.winDisabled,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Three Classic Radzio GroupBoxes: Device Settings | Display options | ASCII display
            if (activeTab != null)
              RadzioControlPanels(
                tab: activeTab,
                dark: dark,
                onUpdateTab: ctrl.updateActiveTab,
              ),

            // 5. Classic Radzio Spreadsheet Grid (+0..+9, Alias | Addr)
            Expanded(
              child: activeTab == null
                  ? const Center(child: Text('No active window'))
                  : RadzioGrid(
                      tab: activeTab,
                      dark: dark,
                      onTapValueCell: (idx) => _onTapValueCell(context, ref, activeTab, idx),
                      onTapAliasCell: (idx) => _openQuickAliasDialog(context, ref, activeTab, idx),
                      onLongPressCell: (idx) => _openRowMetaDialog(context, ref, activeTab, idx),
                    ),
            ),

            // 6. Classic 2-Row Sunken Status Bar
            RadzioStatusBar(
              state: state,
              dark: dark,
              onTapConnection: () => _openConnection(context, ref),
              onResetStats: ctrl.resetStats,
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuButton({
    required String label,
    required Color color,
    required List<PopupMenuEntry<String>> items,
    required ValueChanged<String> onSelected,
  }) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      itemBuilder: (_) => items,
      offset: const Offset(0, 22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(label, style: AppTheme.uiText(size: 12, color: color)),
      ),
    );
  }

  Future<void> _handleMenu(BuildContext context, WidgetRef ref, String value) async {
    final state = ref.read(appControllerProvider);
    final ctrl = ref.read(appControllerProvider.notifier);
    final activeTab = state.activeTab;

    if (value.startsWith('tab_')) {
      final idx = int.tryParse(value.substring(4));
      if (idx != null) ctrl.selectTab(idx);
      return;
    }

    switch (value) {
      case 'new_tab':
        final created = await showDefinitionDialog(
          context: context,
          dialogTitle: 'New Window Definition',
          initialTab: PollTabState(
            id: 'tab_${DateTime.now().microsecondsSinceEpoch}',
            title: 'NONAME${state.tabs.length + 1}',
          ),
        );
        if (created != null) ctrl.addTab(created);
      case 'close_tab':
        ctrl.removeTab(state.activeTabIndex);
      case 'workspace':
        await showWorkspaceDialog(
          context: context,
          onSave: ctrl.saveWorkspace,
          onLoad: ctrl.loadWorkspace,
        );
      case 'csv_toggle':
        await ctrl.toggleCsvRecording();
      case 'csv_share':
        await ctrl.shareCsvFile();
      case 'copy_traffic':
        await Clipboard.setData(
          ClipboardData(text: TrafficExporter.buildTextDump(state.trafficLogs)),
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Traffic log disalin ke clipboard.')),
          );
        }
      case 'clear_traffic':
        ctrl.clearTraffic();
      case 'reset_stats':
        ctrl.resetStats();
      case 'connect':
        await ctrl.connect();
      case 'disconnect':
        await ctrl.disconnect();
      case 'settings':
        await _openConnection(context, ref);
      case 'read_once':
        await ctrl.readOnceActiveTab();
      case 'start_poll':
        ctrl.startPolling();
      case 'stop_poll':
        ctrl.stopPolling();
      case 'pause_poll':
        ctrl.togglePause();
      case 'definition':
        if (activeTab == null) return;
        final updated = await showDefinitionDialog(
          context: context,
          initialTab: activeTab,
        );
        if (updated != null) ctrl.updateActiveTab(updated);
      case 'toggle_addr':
        if (activeTab == null) return;
        ctrl.updateActiveTab(
          activeTab.copyWith(
            addressingMode: activeTab.addressingMode == AddressingMode.zeroBased
                ? AddressingMode.oneBased
                : AddressingMode.zeroBased,
          ),
        );
      case 'toggle_plc':
        if (activeTab == null) return;
        ctrl.updateActiveTab(activeTab.copyWith(showPlcNotation: !activeTab.showPlcNotation));
      case 'traffic':
        await showTrafficMonitorSheet(
          context: context,
          entries: state.trafficLogs,
          paused: state.trafficPaused,
          onTogglePause: ctrl.toggleTrafficPause,
          onClear: ctrl.clearTraffic,
        );
      case 'wakelock':
        await ctrl.toggleKeepScreenOn();
      case 'theme':
        ctrl.toggleDarkMode();
      case 'about':
        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Radzio! Modbus Master Simulator'),
            content: const Text(
              'Porting Android (Flutter + Kotlin USB Serial Bridge).\n\n'
              'Koneksi USB Lapangan:\n'
              'HP USB-C → Adapter OTG USB-A → ATEN USB-to-RS232 (PL2303).\n'
              'Juga mendukung FTDI, CP210x, CH340, Modbus TCP/IP, RTU over TCP, dan Simulasi Loopback.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
            ],
          ),
        );
    }
  }

  Future<void> _openConnection(BuildContext context, WidgetRef ref) async {
    final ctrl = ref.read(appControllerProvider.notifier);
    await ctrl.refreshUsbDevices();
    if (!context.mounted) return;
    await showConnectionSheet(
      context: context,
      initialProfile: ref.read(appControllerProvider).profile,
      usbDevices: ref.read(appControllerProvider).usbDevices,
      onRefreshUsb: ctrl.refreshUsbDevices,
      onRequestPermission: ctrl.requestUsbPermission,
      onSave: ctrl.updateProfile,
      onConnect: ctrl.connect,
    );
  }

  Future<void> _onTapValueCell(
    BuildContext context,
    WidgetRef ref,
    PollTabState tab,
    int rowIdx,
  ) async {
    if (tab.functionCode.isWritable) {
      await _openWriteDialog(context, ref, tab, rowIdx);
    } else if (!tab.functionCode.isBitAccess && rowIdx < tab.registers.length) {
      await _openBitInspector(context, ref, tab, rowIdx);
    } else {
      await _openRowMetaDialog(context, ref, tab, rowIdx);
    }
  }

  Future<void> _openQuickAliasDialog(
    BuildContext context,
    WidgetRef ref,
    PollTabState tab,
    int rowIdx,
  ) async {
    final existing = tab.rowMetadata[rowIdx] ?? const RowMetadata();
    final aliasCtrl = TextEditingController(text: existing.alias);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Alias +$rowIdx'),
        content: TextField(
          controller: aliasCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nama Tag / Alias',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openRowMetaDialog(context, ref, tab, rowIdx);
            },
            child: const Text('Opsi Lanjut...'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, aliasCtrl.text.trim()),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (result != null) {
      ref.read(appControllerProvider.notifier).updateRowMetadata(
            rowIdx,
            existing.copyWith(alias: result),
          );
    }
  }

  Future<void> _openRowMetaDialog(
    BuildContext context,
    WidgetRef ref,
    PollTabState tab,
    int rowIdx,
  ) async {
    final wire = tab.startWireAddress + rowIdx;
    final addrLabel = ModbusAddressing.formatTableAddress(
      wireAddress: wire,
      mode: tab.addressingMode,
      functionCode: tab.functionCode,
      showPlcNotation: tab.showPlcNotation,
      sixDigitPlc: tab.sixDigitPlc,
    );
    final result = await showRowMetadataDialog(
      context: context,
      addressLabel: addrLabel,
      initial: tab.rowMetadata[rowIdx] ?? const RowMetadata(),
      isBitAccess: tab.functionCode.isBitAccess,
    );
    if (result != null) {
      ref.read(appControllerProvider.notifier).updateRowMetadata(rowIdx, result);
    }
  }

  Future<void> _openWriteDialog(
    BuildContext context,
    WidgetRef ref,
    PollTabState tab,
    int rowIdx,
  ) async {
    final ctrl = ref.read(appControllerProvider.notifier);
    final wire = tab.startWireAddress + rowIdx;
    final addrLabel = ModbusAddressing.formatTableAddress(
      wireAddress: wire,
      mode: tab.addressingMode,
      functionCode: tab.functionCode,
      showPlcNotation: tab.showPlcNotation,
      sixDigitPlc: tab.sixDigitPlc,
    );
    final meta = tab.rowMetadata[rowIdx] ?? const RowMetadata();
    final isBit = tab.functionCode.isBitAccess;
    final type = isBit ? RegisterDataType.boolean : (meta.dataTypeOverride ?? tab.defaultDataType);
    final order = meta.endianOverride ?? tab.endianOrder;
    final currentCoil = isBit && rowIdx < tab.coils.length ? tab.coils[rowIdx] : false;
    final currentVal = isBit
        ? (currentCoil ? '1' : '0')
        : RegisterCodec.formatValue(
            registers: tab.registers,
            startIndex: rowIdx,
            type: type,
            order: order,
            scaling: const ScalingConfig(),
            asciiRegisterCount: meta.asciiRegisterCount,
            swapAsciiBytes: meta.swapAsciiBytes,
          );

    await showWriteDialog(
      context: context,
      addressLabel: addrLabel,
      wireAddress: wire,
      isBitAccess: isBit,
      currentCoil: currentCoil,
      dataType: type,
      endianOrder: order,
      currentFormattedValue: currentVal,
      asciiRegisterCount: meta.asciiRegisterCount,
      swapAsciiBytes: meta.swapAsciiBytes,
      onWriteCoil: (val) => ctrl.writeCoil(wireAddress: wire, value: val),
      onWriteRegisters: (regs) => ctrl.writeRegisters(wireAddress: wire, values: regs),
    );
  }

  Future<void> _openBitInspector(
    BuildContext context,
    WidgetRef ref,
    PollTabState tab,
    int rowIdx,
  ) async {
    final ctrl = ref.read(appControllerProvider.notifier);
    final wire = tab.startWireAddress + rowIdx;
    final addrLabel = ModbusAddressing.formatTableAddress(
      wireAddress: wire,
      mode: tab.addressingMode,
      functionCode: tab.functionCode,
      showPlcNotation: tab.showPlcNotation,
      sixDigitPlc: tab.sixDigitPlc,
    );
    await showBitInspectorDialog(
      context: context,
      addressLabel: addrLabel,
      initialValue: tab.registers[rowIdx],
      writable: tab.functionCode.isWritable,
      onWriteRegister: (val) => ctrl.writeRegisters(wireAddress: wire, values: [val]),
      onOpenRowMeta: () => _openRowMetaDialog(context, ref, tab, rowIdx),
    );
  }
}
