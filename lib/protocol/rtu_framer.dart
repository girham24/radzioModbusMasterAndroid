import 'dart:typed_data';
import 'crc16.dart';
import 'modbus_exception.dart';

/// Builds and incrementally reassembles Modbus RTU frames from chunked serial streams.
class RtuFramer {
  RtuFramer._();

  /// Encodes a Modbus RTU ADU: [UnitID (1)] [PDU (N)] [CRC-16 LE (2)].
  static Uint8List encode(int unitId, Uint8List pdu) {
    final body = Uint8List(1 + pdu.length);
    body[0] = unitId & 0xFF;
    body.setRange(1, body.length, pdu);
    return ModbusCrc16.append(body);
  }

  /// Calculates the Modbus RTU silent interval t3.5 in microseconds.
  /// Per Modbus Serial Line spec: for baud > 19200, fixed 1750 us.
  static int calculateT35Microseconds(int baudRate, {int bitsPerChar = 11}) {
    if (baudRate > 19200) {
      return 1750;
    }
    final charTimeUs = (bitsPerChar * 1000000) / baudRate;
    return (3.5 * charTimeUs).ceil();
  }

  /// Predicts the expected total RTU response frame length from the bytes received so far.
  /// Returns null when more header bytes are needed.
  static int? expectedResponseLength(Uint8List buffer) {
    if (buffer.length < 2) return null;
    final fc = buffer[1];

    // Exception response: [UnitID, FC|0x80, ExCode, CRC_L, CRC_H] = 5 bytes
    if ((fc & 0x80) != 0) {
      return 5;
    }

    switch (fc) {
      // Read Coils / Discrete / Holding / Input: [UnitID, FC, ByteCount, Data..., CRC_L, CRC_H]
      case 0x01:
      case 0x02:
      case 0x03:
      case 0x04:
        if (buffer.length < 3) return null;
        return 3 + buffer[2] + 2;

      // Write Single Coil/Reg & Write Multiple Coils/Regs echo: 8 bytes
      case 0x05:
      case 0x06:
      case 0x0F:
      case 0x10:
        return 8;

      default:
        // Unknown function code; rely on timeout or CRC check once buffer grows
        return null;
    }
  }
}

/// Decoded RTU frame ready for PDU parsing.
class RtuFrame {
  const RtuFrame({
    required this.unitId,
    required this.pdu,
    required this.rawFrame,
    required this.crcValid,
  });

  final int unitId;
  final Uint8List pdu;
  final Uint8List rawFrame;
  final bool crcValid;
}

/// Stateful accumulator that safely handles fragmented (chunked) serial reads.
class RtuChunkAccumulator {
  final List<int> _buffer = <int>[];

  int get length => _buffer.length;
  bool get isEmpty => _buffer.isEmpty;

  Uint8List get currentBytes => Uint8List.fromList(_buffer);

  void clear() => _buffer.clear();

  /// Appends incoming chunk bytes and returns a complete [RtuFrame] once available.
  /// Throws nothing on incomplete data; returns null until enough bytes arrive.
  RtuFrame? push(Uint8List chunk) {
    if (chunk.isEmpty) return null;
    _buffer.addAll(chunk);

    final snapshot = Uint8List.fromList(_buffer);
    final expectedLen = RtuFramer.expectedResponseLength(snapshot);
    if (expectedLen == null || snapshot.length < expectedLen) {
      return null;
    }

    final frameBytes = Uint8List.fromList(snapshot.sublist(0, expectedLen));
    _buffer.removeRange(0, expectedLen);

    final valid = ModbusCrc16.verify(frameBytes);
    return RtuFrame(
      unitId: frameBytes[0],
      pdu: Uint8List.fromList(frameBytes.sublist(1, expectedLen - 2)),
      rawFrame: frameBytes,
      crcValid: valid,
    );
  }

  /// Strictly decodes a complete RTU frame, throwing [ModbusProtocolError] on CRC failure.
  static RtuFrame decodeStrict(Uint8List frame) {
    if (frame.length < 4) {
      throw const ModbusProtocolError(
        kind: ModbusErrorKind.invalidFrame,
        message: 'Frame RTU terlalu pendek (< 4 byte).',
      );
    }
    final check = ModbusCrc16.inspect(frame);
    if (!check.valid) {
      final expHex = check.expected.toRadixString(16).toUpperCase().padLeft(4, '0');
      final recHex = check.received.toRadixString(16).toUpperCase().padLeft(4, '0');
      throw ModbusProtocolError(
        kind: ModbusErrorKind.crcError,
        message: 'CRC-16 tidak valid (expected 0x$expHex, received 0x$recHex).',
      );
    }
    return RtuFrame(
      unitId: frame[0],
      pdu: Uint8List.fromList(frame.sublist(1, frame.length - 2)),
      rawFrame: frame,
      crcValid: true,
    );
  }
}
