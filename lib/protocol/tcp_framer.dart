import 'dart:typed_data';
import 'modbus_exception.dart';

/// Parsed Modbus TCP ADU (7-byte MBAP header + PDU).
class TcpFrame {
  const TcpFrame({
    required this.transactionId,
    required this.protocolId,
    required this.lengthField,
    required this.unitId,
    required this.pdu,
    required this.rawFrame,
  });

  final int transactionId;
  final int protocolId;
  final int lengthField;
  final int unitId;
  final Uint8List pdu;
  final Uint8List rawFrame;
}

/// Encodes and decodes Modbus TCP MBAP headers (7 bytes).
class TcpFramer {
  TcpFramer._();

  static const int mbapHeaderLength = 7;
  static const int modbusProtocolId = 0x0000;

  /// Encodes: [TxID(2)][ProtoID=0(2)][Length(2)][UnitID(1)][PDU(N)].
  static Uint8List encode({
    required int transactionId,
    required int unitId,
    required Uint8List pdu,
  }) {
    final lengthField = 1 + pdu.length; // UnitID + PDU
    final frame = Uint8List(mbapHeaderLength + pdu.length);
    final bd = ByteData.sublistView(frame);
    bd.setUint16(0, transactionId & 0xFFFF, Endian.big);
    bd.setUint16(2, modbusProtocolId, Endian.big);
    bd.setUint16(4, lengthField, Endian.big);
    frame[6] = unitId & 0xFF;
    frame.setRange(7, frame.length, pdu);
    return frame;
  }

  /// Decodes a complete Modbus TCP ADU buffer.
  static TcpFrame decode(Uint8List frame, {int? expectedTransactionId}) {
    if (frame.length < mbapHeaderLength + 1) {
      throw const ModbusProtocolError(
        kind: ModbusErrorKind.mbapError,
        message: 'Frame Modbus TCP terlalu pendek (< 8 byte).',
      );
    }
    final bd = ByteData.sublistView(frame);
    final txId = bd.getUint16(0, Endian.big);
    final protoId = bd.getUint16(2, Endian.big);
    final lengthField = bd.getUint16(4, Endian.big);
    final unitId = frame[6];

    if (protoId != modbusProtocolId) {
      throw ModbusProtocolError(
        kind: ModbusErrorKind.mbapError,
        message: 'MBAP Protocol ID bukan 0x0000 (diterima 0x${protoId.toRadixString(16)}).',
      );
    }
    if (lengthField < 2 || frame.length < 6 + lengthField) {
      throw ModbusProtocolError(
        kind: ModbusErrorKind.mbapError,
        message:
            'Panjang frame MBAP tidak cocok (length=$lengthField, actual=${frame.length - 6}).',
      );
    }
    if (expectedTransactionId != null && txId != (expectedTransactionId & 0xFFFF)) {
      throw ModbusProtocolError(
        kind: ModbusErrorKind.mbapError,
        message:
            'Transaction ID mismatch (expected $expectedTransactionId, received $txId).',
      );
    }

    final pduEnd = 6 + lengthField;
    return TcpFrame(
      transactionId: txId,
      protocolId: protoId,
      lengthField: lengthField,
      unitId: unitId,
      pdu: Uint8List.fromList(frame.sublist(7, pduEnd)),
      rawFrame: Uint8List.fromList(frame.sublist(0, pduEnd)),
    );
  }
}

/// Incremental TCP stream accumulator that splits complete MBAP frames cleanly.
class TcpStreamAccumulator {
  final List<int> _buffer = <int>[];

  void clear() => _buffer.clear();

  TcpFrame? push(Uint8List chunk, {int? expectedTransactionId}) {
    if (chunk.isEmpty) return null;
    _buffer.addAll(chunk);

    if (_buffer.length < TcpFramer.mbapHeaderLength) return null;
    final header = ByteData.sublistView(Uint8List.fromList(_buffer.sublist(0, 6)));
    final lengthField = header.getUint16(4, Endian.big);
    final totalLength = 6 + lengthField;
    if (_buffer.length < totalLength) return null;

    final raw = Uint8List.fromList(_buffer.sublist(0, totalLength));
    _buffer.removeRange(0, totalLength);
    return TcpFramer.decode(raw, expectedTransactionId: expectedTransactionId);
  }
}
