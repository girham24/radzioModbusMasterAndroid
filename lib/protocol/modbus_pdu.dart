import 'dart:typed_data';
import 'addressing.dart';
import 'modbus_exception.dart';
import 'modbus_models.dart';

/// Pure PDU encoder & decoder shared identically by RTU, TCP, and RTU-over-TCP.
class ModbusPduCodec {
  ModbusPduCodec._();

  static ModbusRequest buildReadRequest({
    required int unitId,
    required ModbusFunctionCode functionCode,
    required int startWireAddress,
    required int quantity,
  }) {
    if (!functionCode.isRead) {
      throw ArgumentError('Function ${functionCode.shortLabel} is not a read function');
    }
    if (unitId < 0 || unitId > 255) {
      throw RangeError('Unit ID $unitId must be 0..255');
    }
    if (startWireAddress < 0 || startWireAddress > 0xFFFF) {
      throw RangeError('Start wire address $startWireAddress must be 0..65535');
    }
    if (quantity < 1 || quantity > functionCode.maxQuantity) {
      throw RangeError(
        'Quantity $quantity out of range 1..${functionCode.maxQuantity} for ${functionCode.shortLabel}',
      );
    }

    final pdu = Uint8List(5);
    final bd = ByteData.sublistView(pdu);
    pdu[0] = functionCode.code;
    bd.setUint16(1, startWireAddress, Endian.big);
    bd.setUint16(3, quantity, Endian.big);

    return ModbusRequest(
      unitId: unitId,
      functionCode: functionCode,
      startWireAddress: startWireAddress,
      quantity: quantity,
      pdu: pdu,
    );
  }

  /// Splits a large read into protocol-safe chunks (125 registers / 2000 coils).
  static List<ModbusRequest> buildChunkedReadRequests({
    required int unitId,
    required ModbusFunctionCode functionCode,
    required int startWireAddress,
    required int totalQuantity,
  }) {
    final maxPerReq = functionCode.maxQuantity;
    final chunks = <ModbusRequest>[];
    var offset = 0;
    while (offset < totalQuantity) {
      final remaining = totalQuantity - offset;
      final qty = remaining > maxPerReq ? maxPerReq : remaining;
      chunks.add(
        buildReadRequest(
          unitId: unitId,
          functionCode: functionCode,
          startWireAddress: startWireAddress + offset,
          quantity: qty,
        ),
      );
      offset += qty;
    }
    return chunks;
  }

  static ModbusRequest buildWriteSingleCoil({
    required int unitId,
    required int wireAddress,
    required bool value,
  }) {
    final pdu = Uint8List(5);
    final bd = ByteData.sublistView(pdu);
    pdu[0] = ModbusFunctionCode.writeSingleCoil.code;
    bd.setUint16(1, wireAddress, Endian.big);
    bd.setUint16(3, value ? 0xFF00 : 0x0000, Endian.big);

    return ModbusRequest(
      unitId: unitId,
      functionCode: ModbusFunctionCode.writeSingleCoil,
      startWireAddress: wireAddress,
      quantity: 1,
      pdu: pdu,
    );
  }

  static ModbusRequest buildWriteSingleRegister({
    required int unitId,
    required int wireAddress,
    required int value,
  }) {
    final pdu = Uint8List(5);
    final bd = ByteData.sublistView(pdu);
    pdu[0] = ModbusFunctionCode.writeSingleRegister.code;
    bd.setUint16(1, wireAddress, Endian.big);
    bd.setUint16(3, value & 0xFFFF, Endian.big);

    return ModbusRequest(
      unitId: unitId,
      functionCode: ModbusFunctionCode.writeSingleRegister,
      startWireAddress: wireAddress,
      quantity: 1,
      pdu: pdu,
    );
  }

  static ModbusRequest buildWriteMultipleCoils({
    required int unitId,
    required int startWireAddress,
    required List<bool> values,
  }) {
    if (values.isEmpty || values.length > ModbusFunctionCode.writeMultipleCoils.maxQuantity) {
      throw RangeError('Coil count ${values.length} out of range 1..1968');
    }
    final byteCount = (values.length + 7) ~/ 8;
    final pdu = Uint8List(6 + byteCount);
    final bd = ByteData.sublistView(pdu);
    pdu[0] = ModbusFunctionCode.writeMultipleCoils.code;
    bd.setUint16(1, startWireAddress, Endian.big);
    bd.setUint16(3, values.length, Endian.big);
    pdu[5] = byteCount;

    for (var i = 0; i < values.length; i++) {
      if (values[i]) {
        pdu[6 + (i ~/ 8)] |= (1 << (i % 8));
      }
    }

    return ModbusRequest(
      unitId: unitId,
      functionCode: ModbusFunctionCode.writeMultipleCoils,
      startWireAddress: startWireAddress,
      quantity: values.length,
      pdu: pdu,
    );
  }

  static ModbusRequest buildWriteMultipleRegisters({
    required int unitId,
    required int startWireAddress,
    required List<int> values,
  }) {
    if (values.isEmpty ||
        values.length > ModbusFunctionCode.writeMultipleRegisters.maxQuantity) {
      throw RangeError('Register count ${values.length} out of range 1..123');
    }
    final byteCount = values.length * 2;
    final pdu = Uint8List(6 + byteCount);
    final bd = ByteData.sublistView(pdu);
    pdu[0] = ModbusFunctionCode.writeMultipleRegisters.code;
    bd.setUint16(1, startWireAddress, Endian.big);
    bd.setUint16(3, values.length, Endian.big);
    pdu[5] = byteCount;

    for (var i = 0; i < values.length; i++) {
      bd.setUint16(6 + i * 2, values[i] & 0xFFFF, Endian.big);
    }

    return ModbusRequest(
      unitId: unitId,
      functionCode: ModbusFunctionCode.writeMultipleRegisters,
      startWireAddress: startWireAddress,
      quantity: values.length,
      pdu: pdu,
    );
  }

  /// Parses a response PDU and throws [ModbusProtocolError] on exception or malformed data.
  static ModbusResponse parseResponse({
    required int unitId,
    required Uint8List pdu,
    required ModbusRequest request,
  }) {
    if (pdu.isEmpty) {
      throw const ModbusProtocolError(
        kind: ModbusErrorKind.invalidFrame,
        message: 'Response PDU kosong.',
      );
    }

    final fc = pdu[0];
    // Exception response: MSB set (functionCode | 0x80)
    if ((fc & 0x80) != 0) {
      final exCode = pdu.length >= 2 ? pdu[1] : 0;
      final ex = ModbusException(
        functionCode: fc & 0x7F,
        code: exCode,
      );
      throw ModbusProtocolError(
        kind: ModbusErrorKind.exception,
        message: ex.toString(),
        exception: ex,
      );
    }

    if (fc != request.functionCode.code) {
      throw ModbusProtocolError(
        kind: ModbusErrorKind.invalidFrame,
        message:
            'Function code mismatch: expected 0x${request.functionCode.code.toRadixString(16).toUpperCase()}, got 0x${fc.toRadixString(16).toUpperCase()}.',
      );
    }

    final bd = ByteData.sublistView(pdu);

    switch (request.functionCode) {
      case ModbusFunctionCode.readCoils:
      case ModbusFunctionCode.readDiscreteInputs:
        if (pdu.length < 2) {
          throw const ModbusProtocolError(
            kind: ModbusErrorKind.invalidFrame,
            message: 'PDU read coil terlalu pendek.',
          );
        }
        final byteCount = pdu[1];
        if (pdu.length < 2 + byteCount) {
          throw const ModbusProtocolError(
            kind: ModbusErrorKind.invalidFrame,
            message: 'Byte count read coil tidak sesuai panjang PDU.',
          );
        }
        final coils = <bool>[];
        for (var i = 0; i < request.quantity; i++) {
          final byteIdx = 2 + (i ~/ 8);
          final bitIdx = i % 8;
          if (byteIdx < pdu.length) {
            coils.add((pdu[byteIdx] & (1 << bitIdx)) != 0);
          }
        }
        return ModbusResponse(
          unitId: unitId,
          functionCode: fc,
          rawPdu: pdu,
          coils: coils,
        );

      case ModbusFunctionCode.readHoldingRegisters:
      case ModbusFunctionCode.readInputRegisters:
        if (pdu.length < 2) {
          throw const ModbusProtocolError(
            kind: ModbusErrorKind.invalidFrame,
            message: 'PDU read register terlalu pendek.',
          );
        }
        final byteCount = pdu[1];
        if (pdu.length < 2 + byteCount || byteCount < request.quantity * 2) {
          throw const ModbusProtocolError(
            kind: ModbusErrorKind.invalidFrame,
            message: 'Panjang data register tidak sesuai quantity yang diminta.',
          );
        }
        final registers = List<int>.generate(
          request.quantity,
          (i) => bd.getUint16(2 + i * 2, Endian.big),
        );
        return ModbusResponse(
          unitId: unitId,
          functionCode: fc,
          rawPdu: pdu,
          registers: registers,
        );

      case ModbusFunctionCode.writeSingleCoil:
      case ModbusFunctionCode.writeSingleRegister:
        if (pdu.length < 5) {
          throw const ModbusProtocolError(
            kind: ModbusErrorKind.invalidFrame,
            message: 'Response write single terlalu pendek.',
          );
        }
        return ModbusResponse(
          unitId: unitId,
          functionCode: fc,
          rawPdu: pdu,
          writtenAddress: bd.getUint16(1, Endian.big),
          writtenValue: bd.getUint16(3, Endian.big),
          writtenQuantity: 1,
        );

      case ModbusFunctionCode.writeMultipleCoils:
      case ModbusFunctionCode.writeMultipleRegisters:
        if (pdu.length < 5) {
          throw const ModbusProtocolError(
            kind: ModbusErrorKind.invalidFrame,
            message: 'Response write multiple terlalu pendek.',
          );
        }
        return ModbusResponse(
          unitId: unitId,
          functionCode: fc,
          rawPdu: pdu,
          writtenAddress: bd.getUint16(1, Endian.big),
          writtenQuantity: bd.getUint16(3, Endian.big),
        );
    }
  }
}
