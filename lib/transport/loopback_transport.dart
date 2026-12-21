import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import '../protocol/addressing.dart';
import '../protocol/modbus_exception.dart';
import '../protocol/modbus_models.dart';
import '../protocol/modbus_pdu.dart';
import '../protocol/rtu_framer.dart';
import 'modbus_transport.dart';

/// Optional in-memory Modbus RTU Loopback/Simulator for UI testing without PLC hardware.
/// Always clearly labeled as "Simulasi / Loopback" in the UI.
class LoopbackModbusTransport implements ModbusTransport {
  LoopbackModbusTransport() {
    _seedInitialMemory();
  }

  final _disconnectController = StreamController<String>.broadcast();
  final _random = Random(42);
  bool _connected = false;
  int _tick = 0;

  final List<int> _holding = List<int>.filled(256, 0);
  final List<int> _input = List<int>.filled(256, 0);
  final List<bool> _coils = List<bool>.filled(256, false);
  final List<bool> _discrete = List<bool>.filled(256, false);

  void _seedInitialMemory() {
    _holding[0] = 2450; // e.g. 245.0 with factor 0.1
    _holding[1] = 1234;
    // Float32 23.5 (ABCD)
    final f32 = Uint8List(4);
    ByteData.sublistView(f32).setFloat32(0, 23.5, Endian.big);
    _holding[2] = (f32[0] << 8) | f32[1];
    _holding[3] = (f32[2] << 8) | f32[3];
    // ASCII "PUMP"
    _holding[4] = (0x50 << 8) | 0x55;
    _holding[5] = (0x4D << 8) | 0x50;
    _holding[6] = 0x00A5; // bitfield sample
    _coils[0] = true;
    _coils[2] = true;
    _discrete[1] = true;
    _input[0] = 310;
    _input[1] = 500;
  }

  @override
  String get name => 'Simulasi / Loopback';

  @override
  bool get isConnected => _connected;

  @override
  Stream<String> get disconnectEvents => _disconnectController.stream;

  @override
  Future<void> connect() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _connected = true;
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
  }

  @override
  Future<ModbusResponse> execute(
    ModbusRequest request, {
    required Duration timeout,
    TrafficCallback? onTraffic,
  }) async {
    if (!_connected) {
      throw const ModbusProtocolError(
        kind: ModbusErrorKind.disconnected,
        message: 'Mode simulasi belum terhubung.',
      );
    }

    final txFrame = RtuFramer.encode(request.unitId, request.pdu);
    onTraffic?.call(
      isTx: true,
      bytes: txFrame,
      protocolLabel: 'SIM',
      valid: true,
      note: 'Loopback Unit=${request.unitId} ${request.functionCode.shortLabel}',
    );

    await Future<void>.delayed(const Duration(milliseconds: 35));
    _tick++;
    _input[0] = 300 + (_tick % 25);
    if (_tick % 3 == 0) {
      _holding[0] = 2400 + _random.nextInt(120);
    }

    final start = request.startWireAddress;
    final qty = request.quantity;

    if (start + qty > 256) {
      final exPdu = Uint8List.fromList([request.functionCode.code | 0x80, 0x02]);
      final exFrame = RtuFramer.encode(request.unitId, exPdu);
      onTraffic?.call(
        isTx: false,
        bytes: exFrame,
        protocolLabel: 'SIM',
        valid: true,
        note: 'Exception 02 (Illegal Data Address)',
      );
      return ModbusPduCodec.parseResponse(
        unitId: request.unitId,
        pdu: exPdu,
        request: request,
      );
    }

    late Uint8List rxPdu;
    switch (request.functionCode) {
      case ModbusFunctionCode.readCoils:
        final byteCount = (qty + 7) ~/ 8;
        rxPdu = Uint8List(2 + byteCount);
        rxPdu[0] = 0x01;
        rxPdu[1] = byteCount;
        for (var i = 0; i < qty; i++) {
          if (_coils[start + i]) rxPdu[2 + (i ~/ 8)] |= (1 << (i % 8));
        }
      case ModbusFunctionCode.readDiscreteInputs:
        final byteCount = (qty + 7) ~/ 8;
        rxPdu = Uint8List(2 + byteCount);
        rxPdu[0] = 0x02;
        rxPdu[1] = byteCount;
        for (var i = 0; i < qty; i++) {
          if (_discrete[start + i]) rxPdu[2 + (i ~/ 8)] |= (1 << (i % 8));
        }
      case ModbusFunctionCode.readHoldingRegisters:
        rxPdu = Uint8List(2 + qty * 2);
        final bd = ByteData.sublistView(rxPdu);
        rxPdu[0] = 0x03;
        rxPdu[1] = qty * 2;
        for (var i = 0; i < qty; i++) {
          bd.setUint16(2 + i * 2, _holding[start + i], Endian.big);
        }
      case ModbusFunctionCode.readInputRegisters:
        rxPdu = Uint8List(2 + qty * 2);
        final bd = ByteData.sublistView(rxPdu);
        rxPdu[0] = 0x04;
        rxPdu[1] = qty * 2;
        for (var i = 0; i < qty; i++) {
          bd.setUint16(2 + i * 2, _input[start + i], Endian.big);
        }
      case ModbusFunctionCode.writeSingleCoil:
        final val = ByteData.sublistView(request.pdu).getUint16(3, Endian.big);
        _coils[start] = val != 0;
        rxPdu = Uint8List.fromList(request.pdu);
      case ModbusFunctionCode.writeSingleRegister:
        final val = ByteData.sublistView(request.pdu).getUint16(3, Endian.big);
        _holding[start] = val;
        rxPdu = Uint8List.fromList(request.pdu);
      case ModbusFunctionCode.writeMultipleCoils:
        for (var i = 0; i < qty; i++) {
          final byteIdx = 6 + (i ~/ 8);
          final bitIdx = i % 8;
          _coils[start + i] = (request.pdu[byteIdx] & (1 << bitIdx)) != 0;
        }
        rxPdu = Uint8List.fromList(request.pdu.sublist(0, 5));
      case ModbusFunctionCode.writeMultipleRegisters:
        final bd = ByteData.sublistView(request.pdu);
        for (var i = 0; i < qty; i++) {
          _holding[start + i] = bd.getUint16(6 + i * 2, Endian.big);
        }
        rxPdu = Uint8List.fromList(request.pdu.sublist(0, 5));
    }

    final rxFrame = RtuFramer.encode(request.unitId, rxPdu);
    onTraffic?.call(
      isTx: false,
      bytes: rxFrame,
      protocolLabel: 'SIM',
      valid: true,
      note: 'Loopback OK',
    );
    return ModbusPduCodec.parseResponse(
      unitId: request.unitId,
      pdu: rxPdu,
      request: request,
    );
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _disconnectController.close();
  }
}
