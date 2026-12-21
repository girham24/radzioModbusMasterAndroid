import 'package:flutter/material.dart';
import '../../domain/codec/bitfield.dart';
import '../../domain/codec/register_codec.dart';
import '../theme.dart';

/// Interactive 16-bit bitfield inspector dialog allowing users to inspect & toggle single bits.
Future<void> showBitInspectorDialog({
  required BuildContext context,
  required String addressLabel,
  required int initialValue,
  required bool writable,
  required Future<String?> Function(int newValue) onWriteRegister,
  required VoidCallback onOpenRowMeta,
}) async {
  var value = initialValue & 0xFFFF;
  String? errorMsg;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Row(
          children: [
            Expanded(child: Text('Bit Inspector $addressLabel')),
            IconButton(
              tooltip: 'Edit Alias / Tipe Data',
              icon: const Icon(Icons.edit_note),
              onPressed: () {
                Navigator.pop(ctx);
                onOpenRowMeta();
              },
            ),
          ],
        ),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${RegisterCodec.decodeHex16(value)}  •  Dec: $value',
                style: AppTheme.monoStyle.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                Bitfield16.formatGrouped(value),
                style: AppTheme.monoStyle.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 16,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.5,
                ),
                itemBuilder: (_, idx) {
                  final bitIndex = 15 - idx;
                  final isOn = Bitfield16.getBit(value, bitIndex);
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: writable
                        ? () => setState(() => value = Bitfield16.toggleBit(value, bitIndex))
                        : null,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: isOn
                            ? Colors.greenAccent.withValues(alpha: 0.22)
                            : Theme.of(ctx).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                        border: Border.all(
                          color: isOn ? Colors.greenAccent : Theme.of(ctx).dividerColor,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'B$bitIndex',
                            style: const TextStyle(fontSize: 10),
                          ),
                          Text(
                            isOn ? '1' : '0',
                            style: AppTheme.monoStyle.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isOn ? Colors.greenAccent : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
          if (writable)
            FilledButton(
              onPressed: () async {
                final err = await onWriteRegister(value);
                if (!ctx.mounted) return;
                if (err != null) {
                  setState(() => errorMsg = err);
                } else {
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Tulis (FC06)'),
            ),
        ],
      ),
    ),
  );
}
