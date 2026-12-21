import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import '../protocol/modbus_exception.dart';
import '../protocol/modbus_models.dart';
import '../protocol/modbus_pdu.dart';
import '../protocol/tcp_framer.dart';
import 'modbus_transport.dart';

/// Standard Modbus TCP/IP transport using dart:io [Socket].
class TcpModbusTransport implements ModbusTransport {
  TcpModbusTransport({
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
  final _accumulator = TcpStreamAccumulator();
  Completer<TcpFrame>? _pending;
  int? _pendingTxId;
  int _nextTxId = 1;

  @override
  String get name => 'TCP $host:$port';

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
        try {
          final frame = _accumulator.push(
            chunk,
            expectedTransactionId: _pendingTxId,
          );
          if (frame != null && !(_pending?.isCompleted ?? true)) {
            _pending!.complete(frame);
          }
        } catch (e) {
          if (!(_pending?.isCompleted ?? true)) {
            _pending!.completeError(e);
          }
        }
      },
      onError: (Object err) {
        final msg = 'TCP error: $err';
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
              message: 'Koneksi TCP ditutup oleh server.',
            ),
          );
        }
        _handleRemoteClose('Koneksi TCP terputus.');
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
        message: 'TCP belum terhubung.',
      );
    }

    final txId = _nextTxId;
    _nextTxId = (_nextTxId + 1) & 0xFFFF;
    if (_nextTxId == 0) _nextTxId = 1;

    final frame = TcpFramer.encode(
      transactionId: txId,
      unitId: request.unitId,
      pdu: request.pdu,
    );

    _accumulator.clear();
    _pendingTxId = txId;
    final completer = Completer<TcpFrame>();
    _pending = completer;

    onTraffic?.call(
      isTx: true,
      bytes: frame,
      protocolLabel: 'TCP',
      valid: true,
      note: 'TxID=$txId Unit=${request.unitId} ${request.functionCode.shortLabel}',
    );

    socket.add(frame);
    await socket.flush();

    try {
      final responseFrame = await completer.future.timeout(
        timeout,
        onTimeout: () => throw ModbusProtocolError(
          kind: ModbusErrorKind.timeout,
          message: 'Timeout TCP (${timeout.inMilliseconds} ms) menunggu balasan Unit ${request.unitId}.',
        ),
      );
      onTraffic?.call(
        isTx: false,
        bytes: responseFrame.rawFrame,
        protocolLabel: 'TCP',
        valid: true,
        note: 'TxID=${responseFrame.transactionId} MBAP OK',
      );
      return ModbusPduCodec.parseResponse(
        unitId: responseFrame.unitId,
        pdu: responseFrame.pdu,
        request: request,
      );
    } catch (e) {
      if (e is ModbusProtocolError && e.kind == ModbusErrorKind.mbapError) {
        onTraffic?.call(
          isTx: false,
          bytes: Uint8List(0),
          protocolLabel: 'TCP',
          valid: false,
          note: e.message,
        );
      }
      rethrow;
    } finally {
      if (identical(_pending, completer)) {
        _pending = null;
        _pendingTxId = null;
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
          message: 'Koneksi TCP ditutup oleh pengguna.',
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
