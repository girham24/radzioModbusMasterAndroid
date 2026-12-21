import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import '../protocol/modbus_exception.dart';
import '../protocol/modbus_models.dart';
import '../protocol/modbus_pdu.dart';
import '../protocol/rtu_framer.dart';
import 'modbus_transport.dart';

/// Modbus RTU framing sent directly over a raw TCP socket (serial-to-Ethernet gateways).
class RtuOverTcpTransport implements ModbusTransport {
  RtuOverTcpTransport({
    required this.host,
    this.port = 502,
    this.connectTimeout = const Duration(seconds: 5),
  });

  final String host;
  final int port;
  final Duration connectTimeout;

  Socket? _socket;
  StreamSubscription<Uint8List>? _sub;
  final _disconnectController = StreamController<String>.broadcast();
  final _accumulator = RtuChunkAccumulator();
  Completer<RtuFrame>? _pending;

  @override
  String get name => 'RTU/TCP $host:$port';

  @override
  bool get isConnected => _socket != null;

  @override
  Stream<String> get disconnectEvents => _disconnectController.stream;

  @override
  Future<void> connect() async {
    await disconnect();
    final socket = await Socket.connect(host, port, timeout: connectTimeout);
    socket.setOption(SocketOption.tcpNoDelay, true);
    _socket = socket;
    _accumulator.clear();

    _sub = socket.listen(
      (chunk) {
        if (_pending == null || _pending!.isCompleted) return;
        final frame = _accumulator.push(chunk);
        if (frame != null && !(_pending?.isCompleted ?? true)) {
          _pending!.complete(frame);
        }
      },
      onError: (Object err) {
        final msg = 'RTU/TCP error: $err';
        if (!(_pending?.isCompleted ?? true)) {
          _pending!.completeError(
            ModbusProtocolError(kind: ModbusErrorKind.ioError, message: msg),
          );
        }
        _handleRemoteClose(msg);
      },
      onDone: () {
        if (!(_pending?.isCompleted ?? true)) {
          _pending!.completeError(
            const ModbusProtocolError(
              kind: ModbusErrorKind.disconnected,
              message: 'Koneksi RTU/TCP ditutup oleh gateway.',
            ),
          );
        }
        _handleRemoteClose('Koneksi RTU/TCP terputus.');
      },
      cancelOnError: false,
    );
  }

  void _handleRemoteClose(String reason) {
    if (_socket == null) return;
    _sub?.cancel();
    _sub = null;
    _socket?.destroy();
    _socket = null;
    _accumulator.clear();
    _disconnectController.add(reason);
  }

  @override
  Future<ModbusResponse> execute(
    ModbusRequest request, {
    required Duration timeout,
    TrafficCallback? onTraffic,
  }) async {
    final socket = _socket;
    if (socket == null) {
      throw const ModbusProtocolError(
        kind: ModbusErrorKind.disconnected,
        message: 'RTU/TCP belum terhubung.',
      );
    }

    final frame = RtuFramer.encode(request.unitId, request.pdu);
    _accumulator.clear();
    final completer = Completer<RtuFrame>();
    _pending = completer;

    onTraffic?.call(
      isTx: true,
      bytes: frame,
      protocolLabel: 'RTU/TCP',
      valid: true,
      note: 'Unit=${request.unitId} ${request.functionCode.shortLabel}',
    );

    socket.add(frame);
    await socket.flush();

    try {
      final rtuFrame = await completer.future.timeout(
        timeout,
        onTimeout: () => throw ModbusProtocolError(
          kind: ModbusErrorKind.timeout,
          message: 'Timeout RTU/TCP (${timeout.inMilliseconds} ms).',
        ),
      );

      onTraffic?.call(
        isTx: false,
        bytes: rtuFrame.rawFrame,
        protocolLabel: 'RTU/TCP',
        valid: rtuFrame.crcValid,
        note: rtuFrame.crcValid ? 'CRC OK' : 'CRC ERROR',
      );

      if (!rtuFrame.crcValid) {
        throw const ModbusProtocolError(
          kind: ModbusErrorKind.crcError,
          message: 'CRC-16 RTU/TCP tidak valid.',
        );
      }

      return ModbusPduCodec.parseResponse(
        unitId: rtuFrame.unitId,
        pdu: rtuFrame.pdu,
        request: request,
      );
    } finally {
      if (identical(_pending, completer)) {
        _pending = null;
      }
    }
  }

  @override
  Future<void> disconnect() async {
    final sub = _sub;
    final socket = _socket;
    _sub = null;
    _socket = null;
    _accumulator.clear();
    if (!(_pending?.isCompleted ?? true)) {
      _pending!.completeError(
        const ModbusProtocolError(
          kind: ModbusErrorKind.disconnected,
          message: 'Koneksi RTU/TCP ditutup.',
        ),
      );
    }
    _pending = null;
    await sub?.cancel();
    socket?.destroy();
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _disconnectController.close();
  }
}
