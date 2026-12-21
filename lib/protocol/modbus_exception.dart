/// Standard Modbus exception codes with human-readable descriptions.
class ModbusException implements Exception {
  const ModbusException({
    required this.functionCode,
    required this.code,
    this.customMessage,
  });

  final int functionCode;
  final int code;
  final String? customMessage;

  String get name => switch (code) {
        0x01 => 'Illegal Function',
        0x02 => 'Illegal Data Address',
        0x03 => 'Illegal Data Value',
        0x04 => 'Server Device Failure',
        0x05 => 'Acknowledge',
        0x06 => 'Server Device Busy',
        0x08 => 'Memory Parity Error',
        0x0A => 'Gateway Path Unavailable',
        0x0B => 'Gateway Target Device Failed to Respond',
        _ => 'Unknown Exception',
      };

  String get description =>
      customMessage ??
      switch (code) {
        0x01 => 'Function code tidak didukung oleh slave/device.',
        0x02 => 'Alamat register/coil di luar rentang yang tersedia di slave.',
        0x03 => 'Nilai atau quantity data tidak valid untuk slave.',
        0x04 => 'Terjadi kegagalan internal pada slave saat memproses request.',
        0x05 => 'Slave menerima request dan masih memprosesnya (long operation).',
        0x06 => 'Slave sedang sibuk memproses perintah sebelumnya.',
        0x08 => 'Slave mendeteksi kesalahan parity memori.',
        0x0A => 'Gateway tidak dapat mengalokasikan jalur komunikasi internal.',
        0x0B => 'Perangkat target di balik gateway tidak merespons.',
        _ => 'Kode exception Modbus tidak dikenal (0x${codeHex}).',
      };

  String get codeHex => code.toRadixString(16).toUpperCase().padLeft(2, '0');

  @override
  String toString() => 'Exception $codeHex ($name): $description';
}

/// Transport/protocol level error types for clear statistics and UI diagnostics.
enum ModbusErrorKind {
  timeout,
  crcError,
  mbapError,
  exception,
  disconnected,
  invalidFrame,
  ioError,
}

class ModbusProtocolError implements Exception {
  const ModbusProtocolError({
    required this.kind,
    required this.message,
    this.exception,
  });

  final ModbusErrorKind kind;
  final String message;
  final ModbusException? exception;

  @override
  String toString() => message;
}
