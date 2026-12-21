import 'package:flutter/material.dart';
import '../../domain/codec/register_codec.dart';
import '../../domain/codec/scaling.dart';
import '../../protocol/addressing.dart';
import '../../state/app_models.dart';
import '../theme.dart';

/// Classic Radzio! Modbus Master Simulator spreadsheet grid:
/// - Fixed left row headers: `+0`, `+1`, ..., `+9`
/// - Repeating column pairs: `Alias | <start + block*10>` (minimum 2 pairs just like screenshot!)
/// - Crisp white cells, thin gray gridlines, focus outline on active cell, change flash highlight.
class RadzioGrid extends StatefulWidget {
  const RadzioGrid({
    super.key,
    required this.tab,
    required this.dark,
    required this.onTapValueCell,
    required this.onTapAliasCell,
    required this.onLongPressCell,
  });

  final PollTabState tab;
  final bool dark;
  final ValueChanged<int> onTapValueCell;
  final ValueChanged<int> onTapAliasCell;
  final ValueChanged<int> onLongPressCell;

  @override
  State<RadzioGrid> createState() => _RadzioGridState();
}

class _RadzioGridState extends State<RadzioGrid> {
  static const int _rowsPerBlock = 10;
  static const double _rowHeaderW = 54;
  static const double _aliasW = 84;
  static const double _valW = 108;
  static const double _rowH = 22;

  int? _focusedIndex = 0;
  bool _focusedIsAlias = true;

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    final dark = widget.dark;
    final blocksNeeded = (tab.quantity / _rowsPerBlock).ceil();
    final blockCount = blocksNeeded < 2 ? 2 : blocksNeeded; // Match screenshot min 2 pairs!

    final cellBg = dark ? const Color(0xFF14191F) : Colors.white;
    final cellText = dark ? Colors.white : Colors.black;
    final gridColor = dark ? const Color(0xFF2E3845) : const Color(0xFFC8C8C8);
    final headerText = dark ? Colors.white : Colors.black;
    final outerBg = dark ? const Color(0xFF1B2028) : Colors.white;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: AppTheme.sunkenBox(color: outerBg, dark: dark),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minPairsWidth = blockCount * (_aliasW + _valW);
          final availForPairs = (constraints.maxWidth - _rowHeaderW - 2).clamp(0.0, 10000.0);
          final scale = availForPairs > minPairsWidth ? availForPairs / minPairsWidth : 1.0;
          final aliasW = _aliasW * scale;
          final valW = _valW * scale;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Fixed left column: blank corner + "+0" .. "+9"
              SizedBox(
                width: _rowHeaderW,
                child: Column(
                  children: [
                    Container(
                      height: _rowH,
                      width: _rowHeaderW,
                      decoration: AppTheme.raisedBox(dark: dark),
                    ),
                    ...List.generate(_rowsPerBlock, (r) {
                      return Container(
                        height: _rowH,
                        width: _rowHeaderW,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.centerLeft,
                        decoration: AppTheme.raisedBox(dark: dark),
                        child: Text(
                          '+$r',
                          style: AppTheme.monoStyle.copyWith(
                            fontSize: 11.5,
                            color: headerText,
                          ),
                        ),
                      );
                    }),
                    Expanded(
                      child: Container(color: outerBg),
                    ),
                  ],
                ),
              ),
              // Horizontally scrollable pairs of (Alias | Address Block)
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        children: List.generate(blockCount, (b) {
                          final blockWire = tab.startWireAddress + b * _rowsPerBlock;
                          final addrHeader = ModbusAddressing.formatTableAddress(
                            wireAddress: blockWire,
                            mode: tab.addressingMode,
                            functionCode: tab.functionCode,
                            showPlcNotation: tab.showPlcNotation,
                            sixDigitPlc: tab.sixDigitPlc,
                          );
                          return Row(
                            children: [
                              Container(
                                width: aliasW,
                                height: _rowH,
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                alignment: Alignment.centerLeft,
                                decoration: AppTheme.raisedBox(dark: dark),
                                child: Text(
                                  'Alias',
                                  style: AppTheme.uiText(size: 11.5, color: headerText),
                                ),
                              ),
                              Container(
                                width: valW,
                                height: _rowH,
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                alignment: Alignment.centerLeft,
                                decoration: AppTheme.raisedBox(dark: dark),
                                child: Text(
                                  tab.showWireHexSublabel
                                      ? '$addrHeader (${ModbusAddressing.formatWireHex(blockWire)})'
                                      : addrHeader,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.monoStyle.copyWith(
                                    fontSize: 11,
                                    color: headerText,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                      // 10 Data Rows (+0 .. +9)
                      ...List.generate(_rowsPerBlock, (r) {
                        return Row(
                          children: List.generate(blockCount, (b) {
                            final idx = b * _rowsPerBlock + r;
                            final inRange = idx < tab.quantity;
                            final meta = inRange ? tab.rowMetadata[idx] : null;
                            final aliasText = meta?.alias ?? '';
                            final valueText = inRange ? _formatCellValue(tab, idx) : '';
                            final changed = inRange && tab.changedIndices.contains(idx);
                            final isAliasFocus = _focusedIndex == idx && _focusedIsAlias;
                            final isValFocus = _focusedIndex == idx && !_focusedIsAlias;

                            return Row(
                              children: [
                                _buildCell(
                                  width: aliasW,
                                  text: aliasText,
                                  bg: cellBg,
                                  textColor: cellText,
                                  gridColor: gridColor,
                                  focused: isAliasFocus,
                                  align: Alignment.centerLeft,
                                  onTap: inRange
                                      ? () {
                                          setState(() {
                                            _focusedIndex = idx;
                                            _focusedIsAlias = true;
                                          });
                                          widget.onTapAliasCell(idx);
                                        }
                                      : null,
                                  onLongPress: inRange ? () => widget.onLongPressCell(idx) : null,
                                ),
                                _buildCell(
                                  width: valW,
                                  text: valueText,
                                  bg: changed
                                      ? (dark
                                          ? Colors.amber.withValues(alpha: 0.25)
                                          : const Color(0xFFFFF3B0))
                                      : cellBg,
                                  textColor: tab.functionCode.isBitAccess && valueText == '1'
                                      ? (dark ? Colors.greenAccent : const Color(0xFF007A1F))
                                      : cellText,
                                  gridColor: gridColor,
                                  focused: isValFocus,
                                  align: tab.asciiEnabled
                                      ? Alignment.centerLeft
                                      : Alignment.centerRight,
                                  mono: true,
                                  onTap: inRange
                                      ? () {
                                          setState(() {
                                            _focusedIndex = idx;
                                            _focusedIsAlias = false;
                                          });
                                          widget.onTapValueCell(idx);
                                        }
                                      : null,
                                  onLongPress: inRange ? () => widget.onLongPressCell(idx) : null,
                                ),
                              ],
                            );
                          }),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCell({
    required double width,
    required String text,
    required Color bg,
    required Color textColor,
    required Color gridColor,
    required bool focused,
    required Alignment align,
    bool mono = false,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: width,
        height: _rowH,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: align,
        decoration: BoxDecoration(
          color: bg,
          border: focused
              ? Border.all(color: AppTheme.winFocus, width: 1.5)
              : Border(
                  right: BorderSide(color: gridColor, width: 1),
                  bottom: BorderSide(color: gridColor, width: 1),
                ),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: mono
              ? AppTheme.monoStyle.copyWith(fontSize: 11.5, color: textColor)
              : AppTheme.uiText(size: 11.5, color: textColor),
        ),
      ),
    );
  }

  String _formatCellValue(PollTabState tab, int idx) {
    if (tab.functionCode.isBitAccess) {
      if (idx >= tab.coils.length) return '';
      return tab.coils[idx] ? '1' : '0';
    }
    if (idx >= tab.registers.length) return '';
    final meta = tab.rowMetadata[idx];
    if (tab.asciiEnabled && meta?.dataTypeOverride == null) {
      return RegisterCodec.decodeAsciiSingle(tab.registers[idx], tab.asciiDisplayMode);
    }
    return RegisterCodec.formatValue(
      registers: tab.registers,
      startIndex: idx,
      type: meta?.dataTypeOverride ?? tab.defaultDataType,
      order: meta?.endianOverride ?? tab.endianOrder,
      scaling: meta?.scaling ?? const ScalingConfig(),
      asciiRegisterCount: meta?.asciiRegisterCount ?? 2,
      swapAsciiBytes: meta?.swapAsciiBytes ?? false,
    );
  }
}
