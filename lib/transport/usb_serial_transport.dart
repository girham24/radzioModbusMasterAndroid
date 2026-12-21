import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import '../protocol/modbus_exception.dart';
import '../protocol/modbus_models.dart';
import '../protocol/modbus_pdu.dart';
import '../protocol/rtu_framer.dart';
import 'modbus_transport.dart';

/// Platform channel wrapper for Android native UsbSerialBridge.kt.
class UsbSerialNativeClient {
  static const MethodChannel _method =
      MethodChannel('com.modbuspoll.android/usb_serial');
  static const EventChannel _dataChannel =
      EventChannel('com.modbuspoll.android/usb_serial_data');
  static const EventChannel _eventChannel =
      EventChannel('com.modbuspoll.android/usb_serial_events');

  static Stream<Uint8List>? _dataStream;
  static Stream<Map<dynamic, dynamic>>? _eventStream;

  static Stream<Uint8List> get dataStream => _dataStream ??= _dataChannel
      .receiveBroadcastStream()
      .map((event) => event is Uint8List ? event : Uint8List.fromList((event as List).cast<int>()));

  static Stream<Map<dynamic, dynamic>> get eventStream =>
      _eventStream ??= _eventChannel
          .receiveBroadcastStream()
          .map((event) => Map<dynamic, dynamic>.from(event as Map));

  static Future<List<UsbDeviceInfo>> listDevices() async {
    final result = await _method.invokeListMethod<dynamic>('listDevices');
    if (result == null) return const [];
    return result
        .whereType<Map<dynamic, dynamic>>()
        .map(UsbDeviceInfo.fromMap)
        .toList();
  }

  static Future<bool> requestPermission(int deviceId) async {
    final granted = await _method.invokeMethod<bool>('requestPermission', {
      'deviceId': deviceId,
    });
    return granted ?? false;
  }

  static Future<bool> open({
    required int deviceId,
    int portIndex = 0,
    required int baudRate,
    required int dataBits,
    required SerialStopBits stopBits,
    required SerialParity parity,
    required bool dtr,
    required bool rts,
  }) async {
    final ok = await _method.invokeMethod<bool>('open', {
      'deviceId': deviceId,
      'portIndex': portIndex,
      'baudRate': baudRate,
      'dataBits': dataBits,
      'stopBits': stopBits.code,
      'parity': parity.code,
      'dtr': dtr,
      'rts': rts,
    });
    return ok ?? false;
  }

  static Future<void> setControlLines({bool? dtr, bool? rts}) async {
    await _method.invokeMethod<bool>('setControlLines', {
      if (dtr != null) 'dtr': dtr,
      if (rts != null) 'rts': rts,
    });
  }

  static Future<int> write(Uint8List data) async {
    final count = await _method.invokeMethod<int>('write', {'data': data});
    return count ?? 0;
  }

  static Future<void> purge() async {
    await _method.invokeMethod<bool>('purge');
  }

  static Future<void> close() async {
    await _method.invokeMethod<bool>('close');
  }
}

/// Modbus RTU transport over Android USB Host Serial (Prolific/ATEN, FTDI, CP210x, CH340).
class UsbSerialModbusTransport implements ModbusTransport {
  UsbSerialModbusTransport({
    required this.deviceId,
    required this.deviceLabel,
    this.baudRate = 9600,
    this.dataBits = 8,
    this.stopBits = SerialStopBits.one,
    this.parity = SerialParity.none,
    this.dtr = false,
    this.rts = false,
    this.turnaroundDelayMs = 10,
  });

  final int deviceId;
  final String deviceLabel;
  final int baudRate;
  final int dataBits;
  final SerialStopBits stopBits;
  final SerialParity parity;
  final bool dtr;
  final bool rts;
  final int turnaroundDelayMs;

  bool _connected = false;
  StreamSubscription<Uint8List>? _dataSub;
  StreamSubscription<Map<dynamic, dynamic>>? _eventSub;
  final _disconnectController = StreamController<String>.broadcast();
  final _accumulator = RtuChunkAccumulator();
  Completer<RtuFrame>? _pending;
  DateTime? _lastTxFinishedAt;

  @override
  String get name => 'RTU USB $deviceLabel ($baudRate)';

  @override
  bool get isConnected => _connected;

  @override
  Stream<String> get disconnectEvents => _disconnectController.stream;

  @override
  Future<void> connect() async {
    await disconnect();
    final granted = await UsbSerialNativeClient.requestPermission(deviceId);
    if (!granted) {
      throw const ModbusProtocolError(
        kind: ModbusErrorKind.ioError,
        message: 'Izin akses USB ditolak oleh pengguna.',
      );
    }

    await UsbSerialNativeClient.open(
      deviceId: deviceId,
      baudRate: baudRate,
      dataBits: dataBits,
      stopBits: stopBits,
      parity: parity,
      dtr: dtr,
      rts: rts,
    );

    _connected = true;
    _accumulator.clear();

    _dataSub = UsbSerialNativeClient.dataStream.listen(
      (chunk) {
        if (_pending == null || _pending!.isCompleted) return;
        final frame = _accumulator.push(chunk);
        if (frame != null && !(_pending?.isCompleted ?? true)) {
          _pending!.complete(frame);
        }
      },
      onError: (Object err) {
        if (!(_pending?.isCompleted ?? true)) {
          _pending!.completeError(
            ModbusProtocolError(
              kind: ModbusErrorKind.ioError,
              message: 'USB serial read error: $err',
            ),
          );
        }
      },
    );

    _eventSub = UsbSerialNativeClient.eventStream.listen((event) {
      final type = event['event'] as String?;
      final evDevId = (event['deviceId'] as num?)?.toInt();
      if (type == 'detached' && (evDevId == null || evDevId == deviceId)) {
        _handleUnexpectedDisconnect('Adapter USB dicabut saat koneksi aktif.');
      } else if (type == 'error') {
        final msg = (event['message'] as String?) ?? 'USB IO error';
        _handleUnexpectedDisconnect(msg);
      }
    });
  }

  void _handleUnexpectedDisconnect(String reason) {
    if (!_connected) return;
    _connected = false;
    _accumulator.clear();
    if (!(_pending?.isCompleted ?? true)) {
      _pending!.completeError(
        ModbusProtocolError(kind: ModbusErrorKind.disconnected, message: reason),
      );
    }
    _disconnectController.add(reason);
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
        message: 'USB Serial belum terhubung.',
      );
    }

    // Respect RTU inter-frame silent gap (t3.5) and configured turnaround delay.
    final t35Us = RtuFramer.calculateT35Microseconds(baudRate);
    final minGapUs = turnaroundDelayMs * 1000 > t35Us ? turnaroundDelayMs * 1000 : t35Us;
    if (_lastTxFinishedAt != null) {
      final elapsedUs = DateTime.now().difference(_lastTxFinishedAt!).inMicroseconds;
      if (elapsedUs < minGapUs) {
        await Future<void>.delayed(Duration(microseconds: minGapUs - elapsedUs));
      }
    }

    final frame = RtuFramer.encode(request.unitId, request.pdu);
    _accumulator.clear();
    await UsbSerialNativeClient.purge();

    final completer = Completer<RtuFrame>();
    _pending = completer;

    onTraffic?.call(
      isTx: true,
      bytes: frame,
      protocolLabel: 'RTU',
      valid: true,
      note: 'Unit=${request.unitId} ${request.functionCode.shortLabel}',
    );

    await UsbSerialNativeClient.write(frame);

    try {
      final rtuFrame = await completer.future.timeout(
        timeout,
        onTimeout: () {
          final partial = _accumulator.currentBytes;
          if (partial.isNotEmpty) {
            onTraffic?.call(
              isTx: false,
              bytes: partial,
              protocolLabel: 'RTU',
              valid: false,
              note: 'Timeout (frame terpotong ${partial.length} byte)',
            );
          }
          throw ModbusProtocolError(
            kind: ModbusErrorKind.timeout,
            message:
                'Timeout RTU (${timeout.inMilliseconds} ms) menunggu balasan Slave ${request.unitId}.',
          );
        },
      );

      onTraffic?.call(
        isTx: false,
        bytes: rtuFrame.rawFrame,
        protocolLabel: 'RTU',
        valid: rtuFrame.crcValid,
        note: rtuFrame.crcValid ? 'CRC OK' : 'CRC ERROR',
      );

      if (!rtuFrame.crcValid) {
        throw const ModbusProtocolError(
          kind: ModbusErrorKind.crcError,
          message: 'CRC-16 Modbus RTU tidak valid.',
        );
      }

      if (rtuFrame.unitId != request.unitId) {
        throw ModbusProtocolError(
          kind: ModbusErrorKind.invalidFrame,
          message:
              'Unit ID mismatch: expected ${request.unitId}, received ${rtuFrame.unitId}.',
        );
      }

      return ModbusPduCodec.parseResponse(
        unitId: rtuFrame.unitId,
        pdu: rtuFrame.pdu,
        request: request,
      );
    } finally {
      _lastTxFinishedAt = DateTime.now();
      if (identical(_pending, completer)) {
        _pending = null;
      }
    }
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _accumulator.clear();
    if (!(_pending?.isCompleted ?? true)) {
      _pending!.completeError(
        const ModbusProtocolError(
          kind: ModbusErrorKind.disconnected,
          message: 'Koneksi USB Serial ditutup.',
        ),
      );
    }
    _pending = null;
    await _dataSub?.cancel();
    await _eventSub?.cancel();
    _dataSub = null;
    _eventSub = null;
    try {
      await UsbSerialNativeClient.close();
    } catch (_) {
      // Ignore close errors when device was already detached.
    }
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _disconnectController.close();
  }
}
