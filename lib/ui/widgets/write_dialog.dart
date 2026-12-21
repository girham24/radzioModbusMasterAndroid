import 'package:flutter/material.dart';
import '../../domain/codec/data_types.dart';
import '../../domain/codec/register_codec.dart';
import '../theme.dart';

/// Write dialog supporting single coil (FC05), single register (FC06),
/// and multi-register writes (FC16) for INT32/UINT32/FLOAT32/INT64/DOUBLE/ASCII.
Future<void> showWriteDialog({
  required BuildContext context,
  required String addressLabel,
  required int wireAddress,
  required bool isBitAccess,
  required bool currentCoil,
  required RegisterDataType dataType,
  required EndianOrder endianOrder,
  required String currentFormattedValue,
  required int asciiRegisterCount,
  required bool swapAsciiBytes,
  required Future<String?> Function(bool value) onWriteCoil,
  required Future<String?> Function(List<int> regs) onWriteRegisters,
}) async {
  var coilValue = currentCoil;
  final valueCtrl = TextEditingController(
    text: currentFormattedValue == '—' ? '' : currentFormattedValue.split(' ').first,
  );
  String? errorMsg;
  var busy = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final fcHint = isBitAccess
            ? 'FC05 (Write Single Coil)'
            : (dataType.isMultiRegister || (dataType == RegisterDataType.ascii && asciiRegisterCount > 1)
                ? 'FC16 (Write Multiple Registers)'
                : 'FC06 (Write Single Register)');

        return AlertDialog(
          title: Text('Write $addressLabel'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$fcHint • ${isBitAccess ? 'BOOL' : '${dataType.shortLabel} (${endianOrder.code})'}',
                style: AppTheme.monoStyle.copyWith(fontSize: 11, color: Theme.of(ctx).colorScheme.primary),
              ),
              const SizedBox(height: 12),
              if (isBitAccess)
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('0 (OFF)')),
                    ButtonSegment(value: true, label: Text('1 (ON)')),
                  ],
                  selected: {coilValue},
                  onSelectionChanged: (s) => setState(() => coilValue = s.first),
                )
              else
                TextField(
                  controller: valueCtrl,
                  autofocus: true,
                  style: AppTheme.monoStyle,
                  decoration: InputDecoration(
                    labelText: dataType == RegisterDataType.ascii
                        ? 'Teks ASCII ($asciiRegisterCount reg)'
                        : 'Nilai Baru (${dataType.shortLabel})',
                    border: const OutlineInputBorder(),
                  ),
                ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setState(() {
                        busy = true;
                        errorMsg = null;
                      });
                      String? err;
                      if (isBitAccess) {
                        err = await onWriteCoil(coilValue);
                      } else {
                        try {
                          final rawText = valueCtrl.text.trim();
                          final regs = _encodeInput(
                            rawText: rawText,
                            type: dataType,
                            order: endianOrder,
                            asciiRegisterCount: asciiRegisterCount,
                            swapAsciiBytes: swapAsciiBytes,
                          );
                          err = await onWriteRegisters(regs);
                        } catch (e) {
                          err = 'Format nilai tidak valid: $e';
                        }
                      }
                      if (!ctx.mounted) return;
                      if (err != null) {
                        setState(() {
                          busy = false;
                          errorMsg = err;
                        });
                      } else {
                        Navigator.pop(ctx);
                      }
                    },
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Kirim Write'),
            ),
          ],
        );
      },
    ),
  );
}

List<int> _encodeInput({
  required String rawText,
  required RegisterDataType type,
  required EndianOrder order,
  required int asciiRegisterCount,
  required bool swapAsciiBytes,
}) {
  return switch (type) {
    RegisterDataType.int16 => RegisterCodec.encodeInt16(int.parse(rawText)),
    RegisterDataType.uint16 => RegisterCodec.encodeUint16(int.parse(rawText)),
    RegisterDataType.hex16 => RegisterCodec.encodeUint16(
        int.parse(rawText.replaceFirst(RegExp(r'^0x', caseSensitive: false), ''), radix: 16),
      ),
    RegisterDataType.binary16 => RegisterCodec.encodeUint16(
        int.parse(rawText.replaceAll(' ', ''), radix: 2),
      ),
    RegisterDataType.int32 => RegisterCodec.encodeInt32(int.parse(rawText), order),
    RegisterDataType.uint32 => RegisterCodec.encodeUint32(int.parse(rawText), order),
    RegisterDataType.float32 => RegisterCodec.encodeFloat32(double.parse(rawText), order),
    RegisterDataType.int64 => RegisterCodec.encodeInt64(int.parse(rawText), order),
    RegisterDataType.uint64 => RegisterCodec.encodeUint64(BigInt.parse(rawText), order),
    RegisterDataType.float64 => RegisterCodec.encodeFloat64(double.parse(rawText), order),
    RegisterDataType.ascii => RegisterCodec.encodeAscii(
        rawText,
        registerCount: asciiRegisterCount,
        swapBytes: swapAsciiBytes,
      ),
    RegisterDataType.boolean => [rawText == '1' || rawText.toLowerCase() == 'true' ? 1 : 0],
  };
}
