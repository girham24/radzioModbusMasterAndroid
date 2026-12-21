/// Supported Modbus function codes for this Master/Client implementation.
enum ModbusFunctionCode {
  readCoils(0x01, 'FC01', 'Read Coils', true, true, 2000),
  readDiscreteInputs(0x02, 'FC02', 'Read Discrete Inputs', true, false, 2000),
  readHoldingRegisters(0x03, 'FC03', 'Read Holding Registers', false, true, 125),
  readInputRegisters(0x04, 'FC04', 'Read Input Registers', false, false, 125),
  writeSingleCoil(0x05, 'FC05', 'Write Single Coil', true, true, 1),
  writeSingleRegister(0x06, 'FC06', 'Write Single Register', false, true, 1),
  writeMultipleCoils(0x0F, 'FC15', 'Write Multiple Coils', true, true, 1968),
  writeMultipleRegisters(0x10, 'FC16', 'Write Multiple Registers', false, true, 123);

  const ModbusFunctionCode(
    this.code,
    this.shortLabel,
    this.label,
    this.isBitAccess,
    this.isWritable,
    this.maxQuantity,
  );

  final int code;
  final String shortLabel;
  final String label;
  final bool isBitAccess;
  final bool isWritable;
  final int maxQuantity;

  bool get isRead =>
      this == readCoils ||
      this == readDiscreteInputs ||
      this == readHoldingRegisters ||
      this == readInputRegisters;

  static List<ModbusFunctionCode> get readFunctions => const [
        readCoils,
        readDiscreteInputs,
        readHoldingRegisters,
        readInputRegisters,
      ];

  static ModbusFunctionCode? fromCode(int code) {
    for (final fc in ModbusFunctionCode.values) {
      if (fc.code == code) return fc;
    }
    return null;
  }
}

/// Addressing convention used when displaying and entering Modbus addresses.
enum AddressingMode {
  zeroBased('0-Based', 'Protocol address (0 → 0x0000)'),
  oneBased('1-Based', 'Register address (1 → 0x0000)');

  const AddressingMode(this.label, this.description);
  final String label;
  final String description;
}

/// Helper for converting between user-facing addresses, wire addresses, and PLC notation.
class ModbusAddressing {
  ModbusAddressing._();

  /// Converts a user-entered address (0-based or 1-based) to a wire PDU address (0..65535).
  static int toWireAddress(int displayAddress, AddressingMode mode) {
    final wire = mode == AddressingMode.oneBased ? displayAddress - 1 : displayAddress;
    if (wire < 0 || wire > 0xFFFF) {
      throw RangeError(
        'Address $displayAddress (${mode.label}) is out of valid wire range 0..65535',
      );
    }
    return wire;
  }

  /// Converts a wire PDU address (0..65535) to a user-facing address.
  static int toDisplayAddress(int wireAddress, AddressingMode mode) {
    if (wireAddress < 0 || wireAddress > 0xFFFF) {
      throw RangeError('Wire address $wireAddress is out of valid range 0..65535');
    }
    return mode == AddressingMode.oneBased ? wireAddress + 1 : wireAddress;
  }

  /// Formats an address as a 4-digit hex string like `0x0000`.
  static String formatWireHex(int wireAddress) {
    return '0x${wireAddress.toRadixString(16).toUpperCase().padLeft(4, '0')}';
  }

  /// Formats an address in PLC 5-digit or 6-digit notation (e.g. `40001`, `400001`).
  /// Uses the function code prefix: 0=Coils, 1=Discrete Inputs, 3=Input Regs, 4=Holding Regs.
  static String formatPlcNotation(
    int wireAddress,
    ModbusFunctionCode functionCode, {
    bool sixDigit = false,
  }) {
    final prefix = switch (functionCode) {
      ModbusFunctionCode.readCoils ||
      ModbusFunctionCode.writeSingleCoil ||
      ModbusFunctionCode.writeMultipleCoils =>
        0,
      ModbusFunctionCode.readDiscreteInputs => 1,
      ModbusFunctionCode.readInputRegisters => 3,
      ModbusFunctionCode.readHoldingRegisters ||
      ModbusFunctionCode.writeSingleRegister ||
      ModbusFunctionCode.writeMultipleRegisters =>
        4,
    };
    final offset = wireAddress + 1;
    final useSixDigit = sixDigit || offset > 9999;
    final base = useSixDigit ? prefix * 100000 : prefix * 10000;
    final total = base + offset;
    return total.toString().padLeft(useSixDigit ? 6 : 5, '0');
  }

  /// Returns a formatted string suitable for the Address column in the table.
  static String formatTableAddress({
    required int wireAddress,
    required AddressingMode mode,
    required ModbusFunctionCode functionCode,
    required bool showPlcNotation,
    bool sixDigitPlc = false,
  }) {
    if (showPlcNotation) {
      return formatPlcNotation(wireAddress, functionCode, sixDigit: sixDigitPlc);
    }
    return toDisplayAddress(wireAddress, mode).toString();
  }
}
