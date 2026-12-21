import 'dart:typed_data';
import '../protocol/modbus_models.dart';

/// Callback used to emit raw wire frames to the Communication Traffic Monitor.
typedef TrafficCallback = void Function({
  required bool isTx,
  required Uint8List bytes,
  required String protocolLabel,
  bool? valid,
  String? note,
});

/// Shared abstraction for Modbus TCP, Modbus RTU (USB Serial), RTU-over-TCP, and Loopback.
abstract class ModbusTransport {
  String get name;
  bool get isConnected;
  Stream<String> get disconnectEvents;

  Future<void> connect();
  Future<void> disconnect();

  /// Sends a single [ModbusRequest] and awaits its validated [ModbusResponse].
  Future<ModbusResponse> execute(
    ModbusRequest request, {
    required Duration timeout,
    TrafficCallback? onTraffic,
  });

  Future<void> dispose();
}

/// Connection mode selector.
enum ConnectionMode {
  tcp('Modbus TCP/IP'),
  usbSerial('RTU USB Serial'),
  rtuOverTcp('RTU over TCP'),
  loopback('Simulasi / Loopback');

  const ConnectionMode(this.label);
  final String label;
}

/// Serial parity mapping compatible with usb-serial-for-android constants.
enum SerialParity {
  none(0, 'None (N)'),
  odd(1, 'Odd (O)'),
  even(2, 'Even (E)');

  const SerialParity(this.code, this.label);
  final int code;
  final String label;
}

/// Serial stop bits mapping compatible with usb-serial-for-android constants.
enum SerialStopBits {
  one(1, '1'),
  two(2, '2'),
  onePointFive(3, '1.5');

  const SerialStopBits(this.code, this.label);
  final int code;
  final String label;
}

/// Metadata for a detected Android USB serial adapter.
class UsbDeviceInfo {
  const UsbDeviceInfo({
    required this.deviceId,
    required this.deviceName,
    required this.productName,
    required this.manufacturerName,
    required this.vendorId,
    required this.productId,
    required this.driver,
    required this.portCount,
    required this.hasPermission,
  });

  final int deviceId;
  final String deviceName;
  final String productName;
  final String manufacturerName;
  final int vendorId;
  final int productId;
  final String driver;
  final int portCount;
  final bool hasPermission;

  String get vidHex => vendorId.toRadixString(16).toUpperCase().padLeft(4, '0');
  String get pidHex => productId.toRadixString(16).toUpperCase().padLeft(4, '0');
  String get vidPidLabel => 'VID:0x$vidHex  PID:0x$pidHex';

  factory UsbDeviceInfo.fromMap(Map<dynamic, dynamic> map) => UsbDeviceInfo(
        deviceId: (map['deviceId'] as num).toInt(),
        deviceName: (map['deviceName'] as String?) ?? '',
        productName: (map['productName'] as String?) ?? 'USB Serial Device',
        manufacturerName: (map['manufacturerName'] as String?) ?? 'Unknown',
        vendorId: (map['vendorId'] as num).toInt(),
        productId: (map['productId'] as num).toInt(),
        driver: (map['driver'] as String?) ?? 'UnknownDriver',
        portCount: (map['portCount'] as num?)?.toInt() ?? 1,
        hasPermission: (map['hasPermission'] as bool?) ?? false,
      );
}
