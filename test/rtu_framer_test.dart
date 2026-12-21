import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:modbus_poll_mobile/protocol/crc16.dart';
import 'package:modbus_poll_mobile/protocol/rtu_framer.dart';

void main() {
  group('RtuChunkAccumulator', () {
    test('reassembles fragmented RTU FC03 response chunks', () {
      // Slave 1, FC03, ByteCount 4, Data [0x00, 0x0A, 0x01, 0x02]
      final body = Uint8List.fromList([0x01, 0x03, 0x04, 0x00, 0x0A, 0x01, 0x02]);
      final full = ModbusCrc16.append(body);

      final acc = RtuChunkAccumulator();
      expect(acc.push(Uint8List.fromList(full.sublist(0, 1))), isNull);
      expect(acc.push(Uint8List.fromList(full.sublist(1, 3))), isNull);
      expect(acc.push(Uint8List.fromList(full.sublist(3, 6))), isNull);
      final frame = acc.push(Uint8List.fromList(full.sublist(6)));

      expect(frame, isNotNull);
      expect(frame!.crcValid, isTrue);
      expect(frame.unitId, 1);
      expect(frame.pdu, equals(Uint8List.fromList([0x03, 0x04, 0x00, 0x0A, 0x01, 0x02])));
    });

    test('computes t3.5 interval correctly above and below 19200 baud', () {
      expect(RtuFramer.calculateT35Microseconds(9600), greaterThan(3500));
      expect(RtuFramer.calculateT35Microseconds(38400), 1750);
      expect(RtuFramer.calculateT35Microseconds(115200), 1750);
    });
  });
}
