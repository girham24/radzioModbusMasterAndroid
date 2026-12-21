import 'package:flutter/material.dart';
import '../../domain/codec/data_types.dart';
import '../../protocol/addressing.dart';
import '../../state/app_models.dart';

/// Read/Write Definition dialog similar to Modbus Poll's F8 Definition window.
Future<PollTabState?> showDefinitionDialog({
  required BuildContext context,
  required PollTabState initialTab,
  String dialogTitle = 'Read/Write Definition',
}) async {
  final titleCtrl = TextEditingController(text: initialTab.title);
  final unitCtrl = TextEditingController(text: '${initialTab.unitId}');
  final startCtrl = TextEditingController(text: '${initialTab.startAddress}');
  final qtyCtrl = TextEditingController(text: '${initialTab.quantity}');
  final scanCtrl = TextEditingController(text: '${initialTab.scanRateMs}');
  final timeoutCtrl = TextEditingController(text: '${initialTab.timeoutMs}');
  final retryCtrl = TextEditingController(text: '${initialTab.retryCount}');

  var fc = initialTab.functionCode;
  var addrMode = initialTab.addressingMode;
  var showPlc = initialTab.showPlcNotation;
  var sixDigit = initialTab.sixDigitPlc;
  var showWireHex = initialTab.showWireHexSublabel;
  var autoChunk = initialTab.autoChunk;
  var dataType = initialTab.defaultDataType;
  var endian = initialTab.endianOrder;
  String? errorMsg;

  return showDialog<PollTabState>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(dialogTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Tab / Window',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<ModbusFunctionCode>(
                initialValue: fc,
                decoration: const InputDecoration(
                  labelText: 'Function Code',
                  border: OutlineInputBorder(),
                ),
                items: ModbusFunctionCode.readFunctions
                    .map((f) => DropdownMenuItem(value: f, child: Text('${f.shortLabel} — ${f.label}')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      fc = v;
                      if (v.isBitAccess) dataType = RegisterDataType.boolean;
                      if (!v.isBitAccess && dataType == RegisterDataType.boolean) {
                        dataType = RegisterDataType.uint16;
                      }
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: unitCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Slave / Unit ID',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: startCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Start (${addrMode.label})',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Quantity',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: scanCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Scan Rate (ms)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: timeoutCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Timeout (ms)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: retryCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Retry Count',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Addressing Mode', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              SegmentedButton<AddressingMode>(
                segments: const [
                  ButtonSegment(value: AddressingMode.zeroBased, label: Text('0-Based')),
                  ButtonSegment(value: AddressingMode.oneBased, label: Text('1-Based')),
                ],
                selected: {addrMode},
                onSelectionChanged: (s) => setState(() => addrMode = s.first),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tampilkan Notasi PLC (0xxxx / 4xxxx)'),
                value: showPlc,
                onChanged: (v) => setState(() => showPlc = v),
              ),
              if (showPlc)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Format 6-Digit (400001)'),
                  value: sixDigit,
                  onChanged: (v) => setState(() => sixDigit = v),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sub-label Hex Wire Address (0x0000)'),
                value: showWireHex,
                onChanged: (v) => setState(() => showWireHex = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-Chunking (>125 reg / >2000 coils)'),
                value: autoChunk,
                onChanged: (v) => setState(() => autoChunk = v),
              ),
              if (!fc.isBitAccess) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<RegisterDataType>(
                  initialValue: dataType == RegisterDataType.boolean
                      ? RegisterDataType.uint16
                      : dataType,
                  decoration: const InputDecoration(
                    labelText: 'Format Data Global Tab',
                    border: OutlineInputBorder(),
                  ),
                  items: RegisterDataType.registerTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text('${t.shortLabel} — ${t.label}')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => dataType = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<EndianOrder>(
                  initialValue: endian,
                  decoration: const InputDecoration(
                    labelText: 'Byte / Word Order',
                    border: OutlineInputBorder(),
                  ),
                  items: EndianOrder.values
                      .map((e) => DropdownMenuItem(value: e, child: Text('${e.code} — ${e.label}')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => endian = v);
                  },
                ),
              ],
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              final unitId = int.tryParse(unitCtrl.text) ?? 1;
              final startAddr = int.tryParse(startCtrl.text) ?? 0;
              final qty = int.tryParse(qtyCtrl.text) ?? 10;
              if (unitId < 0 || unitId > 255) {
                setState(() => errorMsg = 'Slave/Unit ID harus antara 0–255.');
                return;
              }
              try {
                ModbusAddressing.toWireAddress(startAddr, addrMode);
              } catch (e) {
                setState(() => errorMsg = e.toString());
                return;
              }
              if (qty < 1 || (!autoChunk && qty > fc.maxQuantity)) {
                setState(() => errorMsg = 'Quantity harus 1..${fc.maxQuantity} (atau aktifkan Auto-Chunking).');
                return;
              }
              Navigator.pop(
                ctx,
                initialTab.copyWith(
                  title: titleCtrl.text.trim().isEmpty ? fc.shortLabel : titleCtrl.text.trim(),
                  unitId: unitId,
                  functionCode: fc,
                  addressingMode: addrMode,
                  showPlcNotation: showPlc,
                  sixDigitPlc: sixDigit,
                  showWireHexSublabel: showWireHex,
                  startAddress: startAddr,
                  quantity: qty.clamp(1, 2000),
                  scanRateMs: (int.tryParse(scanCtrl.text) ?? 1000).clamp(100, 60000),
                  timeoutMs: (int.tryParse(timeoutCtrl.text) ?? 1000).clamp(100, 15000),
                  retryCount: (int.tryParse(retryCtrl.text) ?? 1).clamp(0, 5),
                  autoChunk: autoChunk,
                  defaultDataType: dataType,
                  endianOrder: endian,
                ),
              );
            },
            child: const Text('Terapkan'),
          ),
        ],
      ),
    ),
  );
}
