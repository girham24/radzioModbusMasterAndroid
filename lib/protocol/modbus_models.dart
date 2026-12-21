import 'dart:typed_data';
import 'addressing.dart';

/// Encoded request PDU paired with metadata for response validation.
class ModbusRequest {
  const ModbusRequest({
    required this.unitId,
    required this.functionCode,
    required this.startWireAddress,
    required this.quantity,
    required this.pdu,
  });

  final int unitId;
  final ModbusFunctionCode functionCode;
  final int startWireAddress;
  final int quantity;
  final Uint8List pdu;
}

/// Parsed response from a Modbus slave/server.
class ModbusResponse {
  const ModbusResponse({
    required this.unitId,
    required this.functionCode,
    required this.rawPdu,
    this.registers = const [],
    this.coils = const [],
    this.writtenAddress,
    this.writtenValue,
    this.writtenQuantity,
  });

  final int unitId;
  final int functionCode;
  final Uint8List rawPdu;

  /// Populated for FC03 and FC04 (16-bit unsigned values 0..65535).
  final List<int> registers;

  /// Populated for FC01 and FC02.
  final List<bool> coils;

  final int? writtenAddress;
  final int? writtenValue;
  final int? writtenQuantity;
}

/// Helper to format raw bytes as uppercase hex string (`01 03 00 00 00 0A C5 CD`).
String bytesToHex(Uint8List bytes, {int start = 0, int? end}) {
  final limit = end ?? bytes.length;
  if (limit <= start) return '';
  final sb = StringBuffer();
  for (var i = start; i < limit; i++) {
    if (i > start) sb.write(' ');
    sb.write(bytes[i].toRadixString(16).toUpperCase().padLeft(2, '0'));
  }
  return sb.toString();
}
