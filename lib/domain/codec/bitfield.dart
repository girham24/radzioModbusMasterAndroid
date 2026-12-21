/// Utility for inspecting and toggling individual bits of a 16-bit Modbus register.
class Bitfield16 {
  Bitfield16._();

  static bool getBit(int value, int bitIndex) {
    RangeError.checkValueInInterval(bitIndex, 0, 15, 'bitIndex');
    return ((value & 0xFFFF) & (1 << bitIndex)) != 0;
  }

  static int setBit(int value, int bitIndex, bool bitValue) {
    RangeError.checkValueInInterval(bitIndex, 0, 15, 'bitIndex');
    final masked = value & 0xFFFF;
    return bitValue ? (masked | (1 << bitIndex)) : (masked & ~(1 << bitIndex));
  }

  static int toggleBit(int value, int bitIndex) {
    return setBit(value, bitIndex, !getBit(value, bitIndex));
  }

  /// Formats as grouped 4-bit nibbles: `0000 0000 0000 0000`.
  static String formatGrouped(int value) {
    final bin = (value & 0xFFFF).toRadixString(2).padLeft(16, '0');
    return '${bin.substring(0, 4)} ${bin.substring(4, 8)} ${bin.substring(8, 12)} ${bin.substring(12, 16)}';
  }
}
