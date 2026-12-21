import 'package:flutter/material.dart';
import '../../domain/codec/data_types.dart';
import '../../domain/codec/register_codec.dart';
import '../../domain/codec/scaling.dart';
import '../../protocol/addressing.dart';
import '../../state/app_models.dart';
import '../theme.dart';

/// Modbus Poll-style register/coil table with tabular monospace numerals,
/// change highlight, per-row alias & type override, and tap-to-write / bit inspector.
class RegisterTableView extends StatelessWidget {
  const RegisterTableView({
    super.key,
    required this.tab,
    required this.visibleColumns,
    required this.onTapRow,
    required this.onEditRowMeta,
    required this.onOpenBitInspector,
  });

  final PollTabState tab;
  final VisibleColumns visibleColumns;
  final void Function(int rowIndex) onTapRow;
  final void Function(int rowIndex) onEditRowMeta;
  final void Function(int rowIndex) onOpenBitInspector;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final startWire = tab.startWireAddress;
    final isBit = tab.functionCode.isBitAccess;

    return Column(
      children: [
        // Table Header
        Container(
          color: Theme.of(context).cardColor,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              if (visibleColumns.address)
                const SizedBox(
                  width: 82,
                  child: Text('Address', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              if (visibleColumns.alias)
                const Expanded(
                  flex: 2,
                  child: Text('Alias / Tag', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              if (visibleColumns.rawHex)
                const SizedBox(
                  width: 72,
                  child: Text('Raw (Hex)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              if (visibleColumns.value)
                const Expanded(
                  flex: 3,
                  child: Text(
                    'Value (Formatted)',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              const SizedBox(width: 34),
            ],
          ),
        ),
        Divider(height: 1, color: Theme.of(context).dividerColor),
        Expanded(
          child: ListView.separated(
            itemCount: tab.quantity,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              color: Theme.of(context).dividerColor.withValues(alpha: 0.45),
            ),
            itemBuilder: (context, i) {
              final wireAddr = startWire + i;
              final addrLabel = ModbusAddressing.formatTableAddress(
                wireAddress: wireAddr,
                mode: tab.addressingMode,
                functionCode: tab.functionCode,
                showPlcNotation: tab.showPlcNotation,
                sixDigitPlc: tab.sixDigitPlc,
              );
              final wireHex = ModbusAddressing.formatWireHex(wireAddr);
              final meta = tab.rowMetadata[i] ?? const RowMetadata();
              final effectiveType = isBit
                  ? RegisterDataType.boolean
                  : (meta.dataTypeOverride ?? tab.defaultDataType);
              final effectiveOrder = meta.endianOverride ?? tab.endianOrder;
              final changed = tab.changedIndices.contains(i);

              String rawText = '—';
              String valueText = '—';
              if (isBit) {
                if (i < tab.coils.length) {
                  final b = tab.coils[i];
                  rawText = b ? '0x0001' : '0x0000';
                  valueText = b ? '1 (ON)' : '0 (OFF)';
                }
              } else if (i < tab.registers.length) {
                final r = tab.registers[i];
                rawText = RegisterCodec.decodeHex16(r);
                valueText = RegisterCodec.formatValue(
                  registers: tab.registers,
                  startIndex: i,
                  type: effectiveType,
                  order: effectiveOrder,
                  scaling: meta.scaling,
                  asciiRegisterCount: meta.asciiRegisterCount,
                  swapAsciiBytes: meta.swapAsciiBytes,
                );
              }

              return InkWell(
                onTap: () => tab.functionCode.isWritable ? onTapRow(i) : onEditRowMeta(i),
                onLongPress: () => onEditRowMeta(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  color: changed
                      ? Colors.amberAccent.withValues(alpha: 0.16)
                      : (i.isEven ? Colors.transparent : scheme.surfaceContainerHighest.withValues(alpha: 0.18)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      if (visibleColumns.address)
                        SizedBox(
                          width: 82,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                addrLabel,
                                style: AppTheme.monoStyle.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                              if (tab.showWireHexSublabel)
                                Text(
                                  wireHex,
                                  style: AppTheme.monoStyle.copyWith(
                                    fontSize: 10,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      if (visibleColumns.alias)
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  meta.alias.isEmpty ? 'Tag ${i + 1}' : meta.alias,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: meta.alias.isEmpty
                                        ? scheme.onSurfaceVariant
                                        : scheme.onSurface,
                                  ),
                                ),
                                Text(
                                  effectiveType.shortLabel +
                                      (meta.dataTypeOverride != null ? '*' : '') +
                                      (meta.scaling.enabled ? ' [S]' : ''),
                                  style: AppTheme.monoStyle.copyWith(
                                    fontSize: 10,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (visibleColumns.rawHex)
                        SizedBox(
                          width: 72,
                          child: Text(
                            rawText,
                            style: AppTheme.monoStyle.copyWith(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (visibleColumns.value)
                        Expanded(
                          flex: 3,
                          child: Text(
                            valueText,
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.monoStyle.copyWith(
                              fontSize: effectiveType == RegisterDataType.binary16 ? 10 : 13,
                              fontWeight: FontWeight.w700,
                              color: changed
                                  ? Colors.amberAccent
                                  : (isBit && valueText.startsWith('1')
                                      ? Colors.greenAccent
                                      : scheme.onSurface),
                            ),
                          ),
                        ),
                      SizedBox(
                        width: 34,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          tooltip: isBit ? 'Edit Tag' : 'Bit Inspector / Edit Tag',
                          icon: Icon(
                            isBit ? Icons.edit_note : Icons.grid_view,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                          onPressed: () {
                            if (!isBit && i < tab.registers.length) {
                              onOpenBitInspector(i);
                            } else {
                              onEditRowMeta(i);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Dialog for editing a single row's alias, data type override, endian override, and scaling.
Future<RowMetadata?> showRowMetadataDialog({
  required BuildContext context,
  required String addressLabel,
  required RowMetadata initial,
  required bool isBitAccess,
}) async {
  final aliasCtrl = TextEditingController(text: initial.alias);
  final factorCtrl = TextEditingController(text: '${initial.scaling.factor}');
  final offsetCtrl = TextEditingController(text: '${initial.scaling.offset}');
  final decCtrl = TextEditingController(text: '${initial.scaling.decimalPlaces}');
  final unitCtrl = TextEditingController(text: initial.scaling.unit);
  final asciiLenCtrl = TextEditingController(text: '${initial.asciiRegisterCount}');

  var typeOverride = initial.dataTypeOverride;
  var endianOverride = initial.endianOverride;
  var scalingEnabled = initial.scaling.enabled;
  var swapAscii = initial.swapAsciiBytes;

  return showDialog<RowMetadata>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text('Pengaturan Baris $addressLabel'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: aliasCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alias / Nama Tag',
                  border: OutlineInputBorder(),
                ),
              ),
              if (!isBitAccess) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<RegisterDataType?>(
                  initialValue: typeOverride,
                  decoration: const InputDecoration(
                    labelText: 'Override Tipe Data',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Ikuti Global Tab')),
                    ...RegisterDataType.registerTypes.map(
                      (t) => DropdownMenuItem(value: t, child: Text('${t.shortLabel} — ${t.label}')),
                    ),
                  ],
                  onChanged: (v) => setState(() => typeOverride = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<EndianOrder?>(
                  initialValue: endianOverride,
                  decoration: const InputDecoration(
                    labelText: 'Override Endianness (32/64-bit)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Ikuti Global Tab')),
                    ...EndianOrder.values.map(
                      (e) => DropdownMenuItem(value: e, child: Text('${e.code} — ${e.label}')),
                    ),
                  ],
                  onChanged: (v) => setState(() => endianOverride = v),
                ),
                if (typeOverride == RegisterDataType.ascii) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: asciiLenCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Panjang Register ASCII (2 char/reg)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Swap Byte ASCII per Word'),
                    value: swapAscii,
                    onChanged: (v) => setState(() => swapAscii = v),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Linear Scaling ((raw * factor) + offset)'),
                  value: scalingEnabled,
                  onChanged: (v) => setState(() => scalingEnabled = v),
                ),
                if (scalingEnabled) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: factorCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Factor'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: offsetCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Offset'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: decCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Desimal'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(labelText: 'Satuan (e.g. V, °C)'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              final next = RowMetadata(
                alias: aliasCtrl.text.trim(),
                dataTypeOverride: typeOverride,
                endianOverride: endianOverride,
                asciiRegisterCount: (int.tryParse(asciiLenCtrl.text) ?? 2).clamp(1, 32),
                swapAsciiBytes: swapAscii,
                scaling: ScalingConfig(
                  enabled: scalingEnabled,
                  factor: double.tryParse(factorCtrl.text) ?? 1.0,
                  offset: double.tryParse(offsetCtrl.text) ?? 0.0,
                  decimalPlaces: (int.tryParse(decCtrl.text) ?? 2).clamp(0, 8),
                  unit: unitCtrl.text.trim(),
                ),
              );
              Navigator.pop(ctx, next);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}
