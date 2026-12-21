import 'package:flutter/material.dart';
import '../../domain/codec/data_types.dart';
import '../../protocol/addressing.dart';
import '../../state/app_models.dart';
import '../theme.dart';
import 'radzio_widgets.dart';

/// Displays the 3 iconic Radzio! GroupBoxes:
/// 1) Device Settings  2) Display options  3) ASCII display
class RadzioControlPanels extends StatefulWidget {
  const RadzioControlPanels({
    super.key,
    required this.tab,
    required this.dark,
    required this.onUpdateTab,
  });

  final PollTabState tab;
  final bool dark;
  final ValueChanged<PollTabState> onUpdateTab;

  @override
  State<RadzioControlPanels> createState() => _RadzioControlPanelsState();
}

class _RadzioControlPanelsState extends State<RadzioControlPanels> {
  late final TextEditingController _unitCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _lenCtrl;

  @override
  void initState() {
    super.initState();
    _unitCtrl = TextEditingController(text: '${widget.tab.unitId}');
    _addrCtrl = TextEditingController(text: '${widget.tab.startAddress}');
    _lenCtrl = TextEditingController(text: '${widget.tab.quantity}');
  }

  @override
  void didUpdateWidget(covariant RadzioControlPanels oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tab.id != widget.tab.id ||
        oldWidget.tab.unitId != widget.tab.unitId) {
      _syncText(_unitCtrl, '${widget.tab.unitId}');
    }
    if (oldWidget.tab.id != widget.tab.id ||
        oldWidget.tab.startAddress != widget.tab.startAddress) {
      _syncText(_addrCtrl, '${widget.tab.startAddress}');
    }
    if (oldWidget.tab.id != widget.tab.id ||
        oldWidget.tab.quantity != widget.tab.quantity) {
      _syncText(_lenCtrl, '${widget.tab.quantity}');
    }
  }

  void _syncText(TextEditingController c, String value) {
    if (c.text != value) c.text = value;
  }

  @override
  void dispose() {
    _unitCtrl.dispose();
    _addrCtrl.dispose();
    _lenCtrl.dispose();
    super.dispose();
  }

  String _radzioFcName(ModbusFunctionCode fc) => switch (fc) {
        ModbusFunctionCode.readCoils => 'Coil status',
        ModbusFunctionCode.readDiscreteInputs => 'Input status',
        ModbusFunctionCode.readHoldingRegisters => 'Holding registers',
        ModbusFunctionCode.readInputRegisters => 'Input registers',
        _ => fc.label,
      };

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    final dark = widget.dark;
    final isBit = tab.functionCode.isBitAccess;
    final displayEnabled = !isBit && !tab.asciiEnabled;
    final asciiEnabled = !isBit;
    final labelColor = dark ? Colors.white : AppTheme.winText;

    // Selected radio key encoding both type & endianness (matching Radzio's 8 radios).
    final currentDisplayKey = _displayKeyOf(tab.defaultDataType, tab.endianOrder);

    final deviceBox = RadzioGroupBox(
      title: 'Device Settings',
      dark: dark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 56,
                child: Text('Device ID', style: AppTheme.uiText(size: 11, color: labelColor)),
              ),
              RadzioNumberField(
                width: 34,
                controller: _unitCtrl,
                dark: dark,
                onSubmitted: (v) {
                  final parsed = int.tryParse(v.trim());
                  if (parsed != null && parsed >= 0 && parsed <= 255) {
                    widget.onUpdateTab(tab.copyWith(unitId: parsed));
                  }
                },
              ),
              const SizedBox(width: 6),
              Container(
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: AppTheme.sunkenBox(dark: dark),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ModbusFunctionCode>(
                    value: tab.functionCode,
                    isDense: true,
                    dropdownColor: dark ? const Color(0xFF232A34) : Colors.white,
                    style: AppTheme.uiText(
                      size: 11,
                      color: dark ? Colors.white : Colors.black,
                    ),
                    items: ModbusFunctionCode.readFunctions
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(_radzioFcName(f)),
                          ),
                        )
                        .toList(),
                    onChanged: (fc) {
                      if (fc == null) return;
                      widget.onUpdateTab(
                        tab.copyWith(
                          functionCode: fc,
                          defaultDataType: fc.isBitAccess
                              ? RegisterDataType.boolean
                              : (tab.defaultDataType == RegisterDataType.boolean
                                  ? RegisterDataType.uint16
                                  : tab.defaultDataType),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 56,
                child: Text('Address', style: AppTheme.uiText(size: 11, color: labelColor)),
              ),
              RadzioNumberField(
                width: 44,
                controller: _addrCtrl,
                dark: dark,
                onSubmitted: (v) {
                  final parsed = int.tryParse(v.trim());
                  if (parsed != null && parsed >= 0 && parsed <= 65535) {
                    widget.onUpdateTab(tab.copyWith(startAddress: parsed));
                  }
                },
              ),
              const SizedBox(width: 12),
              Text('Length', style: AppTheme.uiText(size: 11, color: labelColor)),
              const SizedBox(width: 6),
              RadzioNumberField(
                width: 44,
                controller: _lenCtrl,
                dark: dark,
                onSubmitted: (v) {
                  final parsed = int.tryParse(v.trim());
                  if (parsed != null && parsed >= 1 && parsed <= 2000) {
                    widget.onUpdateTab(tab.copyWith(quantity: parsed));
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );

    final displayBox = RadzioGroupBox(
      title: 'Display options',
      dark: dark,
      padding: const EdgeInsets.fromLTRB(8, 10, 10, 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.decimal,
                groupValue: currentDisplayKey,
                label: 'Decimal',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.integer,
                groupValue: currentDisplayKey,
                label: 'Integer',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.hexadecimal,
                groupValue: currentDisplayKey,
                label: 'Hexadecimal',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.binary,
                groupValue: currentDisplayKey,
                label: 'Binary',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
            ],
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.float32,
                groupValue: currentDisplayKey,
                label: '32bit float',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.float32Sw,
                groupValue: currentDisplayKey,
                label: '32bit sw. float',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.float64,
                groupValue: currentDisplayKey,
                label: '64bit float',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
              RadzioRadio<_DisplayOpt>(
                value: _DisplayOpt.float64Sw,
                groupValue: currentDisplayKey,
                label: '64bit sw. float',
                enabled: displayEnabled,
                dark: dark,
                onChanged: _applyDisplayOpt,
              ),
            ],
          ),
        ],
      ),
    );

    final asciiBox = RadzioGroupBox(
      title: 'ASCII display',
      dark: dark,
      padding: const EdgeInsets.fromLTRB(8, 10, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: asciiEnabled
                ? () => widget.onUpdateTab(tab.copyWith(asciiEnabled: !tab.asciiEnabled))
                : null,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: asciiEnabled
                          ? (dark ? const Color(0xFF14191F) : Colors.white)
                          : (dark ? const Color(0xFF20262E) : const Color(0xFFF3F3F3)),
                      border: Border.all(
                        color: asciiEnabled
                            ? (dark ? Colors.white70 : Colors.black87)
                            : (dark ? const Color(0xFF55606E) : const Color(0xFFAEAEAE)),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: tab.asciiEnabled && asciiEnabled
                        ? Icon(
                            Icons.check,
                            size: 10,
                            color: dark ? Colors.lightBlueAccent : Colors.black,
                          )
                        : null,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Enable',
                    style: AppTheme.uiText(
                      size: 11,
                      color: asciiEnabled
                          ? labelColor
                          : (dark ? const Color(0xFF6B7785) : AppTheme.winDisabled),
                    ),
                  ),
                ],
              ),
            ),
          ),
          RadzioRadio<AsciiDisplayMode>(
            value: AsciiDisplayMode.oneCharPerReg,
            groupValue: tab.asciiDisplayMode,
            label: AsciiDisplayMode.oneCharPerReg.label,
            enabled: asciiEnabled && tab.asciiEnabled,
            dark: dark,
            onChanged: (m) => widget.onUpdateTab(tab.copyWith(asciiDisplayMode: m)),
          ),
          RadzioRadio<AsciiDisplayMode>(
            value: AsciiDisplayMode.twoCharPerReg,
            groupValue: tab.asciiDisplayMode,
            label: AsciiDisplayMode.twoCharPerReg.label,
            enabled: asciiEnabled && tab.asciiEnabled,
            dark: dark,
            onChanged: (m) => widget.onUpdateTab(tab.copyWith(asciiDisplayMode: m)),
          ),
          RadzioRadio<AsciiDisplayMode>(
            value: AsciiDisplayMode.twoCharPerRegSwap,
            groupValue: tab.asciiDisplayMode,
            label: AsciiDisplayMode.twoCharPerRegSwap.label,
            enabled: asciiEnabled && tab.asciiEnabled,
            dark: dark,
            onChanged: (m) => widget.onUpdateTab(tab.copyWith(asciiDisplayMode: m)),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      color: dark ? const Color(0xFF232A34) : AppTheme.winBg,
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            deviceBox,
            const SizedBox(width: 8),
            displayBox,
            const SizedBox(width: 8),
            asciiBox,
          ],
        ),
      ),
    );
  }

  void _applyDisplayOpt(_DisplayOpt opt) {
    final tab = widget.tab;
    final updated = switch (opt) {
      _DisplayOpt.decimal =>
        tab.copyWith(defaultDataType: RegisterDataType.uint16, asciiEnabled: false),
      _DisplayOpt.integer =>
        tab.copyWith(defaultDataType: RegisterDataType.int16, asciiEnabled: false),
      _DisplayOpt.hexadecimal =>
        tab.copyWith(defaultDataType: RegisterDataType.hex16, asciiEnabled: false),
      _DisplayOpt.binary =>
        tab.copyWith(defaultDataType: RegisterDataType.binary16, asciiEnabled: false),
      _DisplayOpt.float32 => tab.copyWith(
          defaultDataType: RegisterDataType.float32,
          endianOrder: EndianOrder.abcd,
          asciiEnabled: false,
        ),
      _DisplayOpt.float32Sw => tab.copyWith(
          defaultDataType: RegisterDataType.float32,
          endianOrder: EndianOrder.cdab,
          asciiEnabled: false,
        ),
      _DisplayOpt.float64 => tab.copyWith(
          defaultDataType: RegisterDataType.float64,
          endianOrder: EndianOrder.abcd,
          asciiEnabled: false,
        ),
      _DisplayOpt.float64Sw => tab.copyWith(
          defaultDataType: RegisterDataType.float64,
          endianOrder: EndianOrder.cdab,
          asciiEnabled: false,
        ),
    };
    widget.onUpdateTab(updated);
  }

  _DisplayOpt _displayKeyOf(RegisterDataType type, EndianOrder order) {
    return switch (type) {
      RegisterDataType.int16 => _DisplayOpt.integer,
      RegisterDataType.hex16 => _DisplayOpt.hexadecimal,
      RegisterDataType.binary16 => _DisplayOpt.binary,
      RegisterDataType.float32 =>
        order == EndianOrder.cdab ? _DisplayOpt.float32Sw : _DisplayOpt.float32,
      RegisterDataType.float64 =>
        order == EndianOrder.cdab ? _DisplayOpt.float64Sw : _DisplayOpt.float64,
      _ => _DisplayOpt.decimal,
    };
  }
}

enum _DisplayOpt {
  decimal,
  integer,
  hexadecimal,
  binary,
  float32,
  float32Sw,
  float64,
  float64Sw,
}
