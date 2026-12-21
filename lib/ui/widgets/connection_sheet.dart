import 'package:flutter/material.dart';
import '../../state/app_models.dart';
import '../../transport/modbus_transport.dart';
import '../theme.dart';

/// Bottom sheet for configuring TCP/IP, RTU USB Serial (ATEN/Prolific/FTDI/CP210x/CH340),
/// RTU-over-TCP, or optional Simulation/Loopback mode.
Future<void> showConnectionSheet({
  required BuildContext context,
  required ConnectionProfile initialProfile,
  required List<UsbDeviceInfo> usbDevices,
  required Future<void> Function() onRefreshUsb,
  required Future<void> Function(UsbDeviceInfo device) onRequestPermission,
  required void Function(ConnectionProfile profile) onSave,
  required Future<void> Function() onConnect,
}) async {
  var profile = initialProfile;
  final hostCtrl = TextEditingController(text: profile.host);
  final portCtrl = TextEditingController(text: '${profile.port}');
  final turnaroundCtrl = TextEditingController(text: '${profile.turnaroundDelayMs}');

  const baudRates = [1200, 2400, 4800, 9600, 19200, 38400, 57600, 115200, 230400];

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Pengaturan Koneksi',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ConnectionMode.values.map((m) {
                    final selected = profile.mode == m;
                    return ChoiceChip(
                      label: Text(m.label),
                      selected: selected,
                      onSelected: (_) => setState(() => profile = profile.copyWith(mode: m)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                if (profile.mode == ConnectionMode.tcp ||
                    profile.mode == ConnectionMode.rtuOverTcp) ...[
                  TextField(
                    controller: hostCtrl,
                    decoration: const InputDecoration(
                      labelText: 'IP Address / Hostname',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: portCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Port (default 502)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (profile.mode == ConnectionMode.usbSerial) ...[
                  Row(
                    children: [
                      const Text(
                        'Perangkat USB Serial (OTG)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () async {
                          await onRefreshUsb();
                          if (ctx.mounted) setState(() {});
                        },
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Scan'),
                      ),
                    ],
                  ),
                  if (usbDevices.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme.of(ctx).dividerColor),
                      ),
                      child: const Text(
                        'Belum ada adapter terdeteksi.\nPastikan USB-C → USB-A (OTG) → ATEN USB-to-RS232 terpasang, lalu tekan Scan.',
                        style: TextStyle(fontSize: 12),
                      ),
                    )
                  else
                    ...usbDevices.map((dev) {
                      final isSelected = profile.selectedDeviceId == dev.deviceId;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            Icons.usb,
                            color: isSelected
                                ? Theme.of(ctx).colorScheme.primary
                                : Theme.of(ctx).colorScheme.outline,
                          ),
                          title: Text(dev.productName, style: const TextStyle(fontSize: 13)),
                          subtitle: Text(
                            '${dev.vidPidLabel}\nDriver: ${dev.driver} • ${dev.hasPermission ? "Izin OK" : "Belum diizinkan"}',
                            style: AppTheme.monoStyle.copyWith(fontSize: 11),
                          ),
                          isThreeLine: true,
                          trailing: dev.hasPermission
                              ? (isSelected
                                  ? const Icon(Icons.check_circle, color: Colors.greenAccent)
                                  : null)
                              : OutlinedButton(
                                  onPressed: () async {
                                    await onRequestPermission(dev);
                                    if (ctx.mounted) setState(() {});
                                  },
                                  child: const Text('Izinkan'),
                                ),
                          onTap: () => setState(
                            () => profile = profile.copyWith(
                              selectedDeviceId: dev.deviceId,
                              selectedDeviceLabel: '${dev.productName} (${dev.driver})',
                            ),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: baudRates.contains(profile.baudRate) ? profile.baudRate : 9600,
                          decoration: const InputDecoration(
                            labelText: 'Baud Rate',
                            border: OutlineInputBorder(),
                          ),
                          items: baudRates
                              .map((b) => DropdownMenuItem(value: b, child: Text('$b')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => profile = profile.copyWith(baudRate: v));
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: profile.dataBits,
                          decoration: const InputDecoration(
                            labelText: 'Data Bits',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 7, child: Text('7')),
                            DropdownMenuItem(value: 8, child: Text('8')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => profile = profile.copyWith(dataBits: v));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<SerialParity>(
                          initialValue: profile.parity,
                          decoration: const InputDecoration(
                            labelText: 'Parity',
                            border: OutlineInputBorder(),
                          ),
                          items: SerialParity.values
                              .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => profile = profile.copyWith(parity: v));
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<SerialStopBits>(
                          initialValue: profile.stopBits,
                          decoration: const InputDecoration(
                            labelText: 'Stop Bits',
                            border: OutlineInputBorder(),
                          ),
                          items: SerialStopBits.values
                              .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => profile = profile.copyWith(stopBits: v));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('DTR'),
                          value: profile.dtr,
                          onChanged: (v) => setState(() => profile = profile.copyWith(dtr: v)),
                        ),
                      ),
                      Expanded(
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('RTS'),
                          value: profile.rts,
                          onChanged: (v) => setState(() => profile = profile.copyWith(rts: v)),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: turnaroundCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Turnaround / Inter-frame Delay (ms)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (profile.mode == ConnectionMode.loopback)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amberAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.5)),
                    ),
                    child: const Text(
                      'Mode Simulasi / Loopback (Offline) hanya untuk pengujian UI tanpa perangkat PLC/RS232 fisik. Semua transaksi tetap memakai framing CRC-16 RTU asli.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          final updated = profile.copyWith(
                            host: hostCtrl.text.trim(),
                            port: int.tryParse(portCtrl.text) ?? 502,
                            turnaroundDelayMs:
                                (int.tryParse(turnaroundCtrl.text) ?? 10).clamp(0, 2000),
                          );
                          onSave(updated);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Simpan Saja'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final updated = profile.copyWith(
                            host: hostCtrl.text.trim(),
                            port: int.tryParse(portCtrl.text) ?? 502,
                            turnaroundDelayMs:
                                (int.tryParse(turnaroundCtrl.text) ?? 10).clamp(0, 2000),
                          );
                          onSave(updated);
                          Navigator.pop(ctx);
                          await onConnect();
                        },
                        icon: const Icon(Icons.link),
                        label: const Text('Connect'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
