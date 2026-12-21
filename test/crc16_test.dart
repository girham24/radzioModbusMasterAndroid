import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:modbus_poll_mobile/protocol/crc16.dart';

void main() {
  group('ModbusCrc16', () {
    test('computes canonical FC03 read request CRC', () {
      // Standard Modbus RTU example: 01 03 00 00 00 0A -> CRC 0xCDC5 (LE: C5 CD)
      final payload = Uint8List.fromList([0x01, 0x03, 0x00, 0x00, 0x00, 0x0A]);
      final crc = ModbusCrc16.compute(payload);
      expect(crc, 0xCDC5);

      final frame = ModbusCrc16.append(payload);
      expect(frame, equals(Uint8List.fromList([0x01, 0x03, 0x00, 0x00, 0x00, 0x0A, 0xC5, 0xCD])));
      expect(ModbusCrc16.verify(frame), isTrue);
    });

    test('detects corrupted CRC byte', () {
      final corrupted = Uint8List.fromList([0x01, 0x03, 0x00, 0x00, 0x00, 0x0A, 0xC5, 0xCE]);
      expect(ModbusCrc16.verify(corrupted), isFalse);
      final info = ModbusCrc16.inspect(corrupted);
      expect(info.valid, isFalse);
      expect(info.expected, 0xCDC5);
      expect(info.received, 0xCEC5);
    });

    test('rejects frames shorter than 4 bytes', () {
      expect(ModbusCrc16.verify(Uint8List.fromList([0x01, 0x03, 0x00])), isFalse);
    });
  });
}
