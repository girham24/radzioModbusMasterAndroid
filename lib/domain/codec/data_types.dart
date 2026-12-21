/// Byte and word order conventions for 32-bit and 64-bit Modbus values.
enum EndianOrder {
  abcd('AB CD', 'Big Endian (BE)'),
  cdab('CD AB', 'Word Swap (Mid-BE)'),
  badc('BA DC', 'Byte Swap (Mid-LE)'),
  dcba('DC BA', 'Little Endian (LE)');

  const EndianOrder(this.code, this.label);
  final String code;
  final String label;
}

/// Radzio-style ASCII display modes when ASCII display is enabled.
enum AsciiDisplayMode {
  oneCharPerReg('1 char/reg'),
  twoCharPerReg('2 char/reg'),
  twoCharPerRegSwap('2 char/reg sw');

  const AsciiDisplayMode(this.label);
  final String label;
}

/// Supported Modbus register/coil display & encoding formats.
enum RegisterDataType {
  boolean('BOOL', 'Boolean / Coil', 1),
  binary16('BIN16', 'Binary 16-bit', 1),
  int16('INT16', 'Signed 16-bit', 1),
  uint16('UINT16', 'Unsigned 16-bit', 1),
  hex16('HEX16', 'Hexadecimal 16-bit', 1),
  int32('INT32', 'Signed 32-bit', 2),
  uint32('UINT32', 'Unsigned 32-bit', 2),
  float32('FLOAT32', 'Float 32-bit (IEEE 754)', 2),
  int64('INT64', 'Signed 64-bit', 4),
  uint64('UINT64', 'Unsigned 64-bit', 4),
  float64('DOUBLE', 'Double 64-bit (IEEE 754)', 4),
  ascii('ASCII', 'ASCII String', 1);

  const RegisterDataType(this.shortLabel, this.label, this.registerCount);
  final String shortLabel;
  final String label;
  final int registerCount;

  bool get isMultiRegister => registerCount > 1;
  bool get isNumeric =>
      this == int16 ||
      this == uint16 ||
      this == int32 ||
      this == uint32 ||
      this == float32 ||
      this == int64 ||
      this == uint64 ||
      this == float64;

  static List<RegisterDataType> get registerTypes => const [
        int16,
        uint16,
        hex16,
        binary16,
        int32,
        uint32,
        float32,
        int64,
        uint64,
        float64,
        ascii,
      ];
}
