import 'dart:typed_data';

/// Standard Modbus RTU CRC-16 (polynomial 0xA001, initial value 0xFFFF).
/// Transmitted little-endian: Low byte first, High byte second.
class ModbusCrc16 {
  ModbusCrc16._();

  static int compute(Uint8List data, {int start = 0, int? end}) {
    final limit = end ?? data.length;
    var crc = 0xFFFF;
    for (var i = start; i < limit; i++) {
      crc ^= data[i] & 0xFF;
      for (var bit = 0; bit < 8; bit++) {
        if ((crc & 0x0001) != 0) {
          crc = (crc >> 1) ^ 0xA001;
        } else {
          crc >>= 1;
        }
      }
    }
    return crc & 0xFFFF;
  }

  /// Appends 2-byte little-endian CRC to [payload] and returns a new [Uint8List].
  static Uint8List append(Uint8List payload) {
    final crc = compute(payload);
    final frame = Uint8List(payload.length + 2);
    frame.setRange(0, payload.length, payload);
    frame[payload.length] = crc & 0xFF; // Low byte first
    frame[payload.length + 1] = (crc >> 8) & 0xFF; // High byte second
    return frame;
  }

  /// Validates that [frame] has at least 4 bytes and matching trailing CRC-16.
  static bool verify(Uint8List frame) {
    if (frame.length < 4) return false;
    final expected = compute(frame, end: frame.length - 2);
    final receivedLow = frame[frame.length - 2];
    final receivedHigh = frame[frame.length - 1];
    final received = (receivedHigh << 8) | receivedLow;
    return expected == received;
  }

  /// Returns true if the CRC bytes are valid and also returns both values.
  static ({bool valid, int expected, int received}) inspect(Uint8List frame) {
    if (frame.length < 4) {
      return (valid: false, expected: 0, received: 0);
    }
    final expected = compute(frame, end: frame.length - 2);
    final received = (frame[frame.length - 1] << 8) | frame[frame.length - 2];
    return (valid: expected == received, expected: expected, received: received);
  }
}
