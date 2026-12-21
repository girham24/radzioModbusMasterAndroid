import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:modbus_poll_mobile/protocol/modbus_exception.dart';
import 'package:modbus_poll_mobile/protocol/tcp_framer.dart';

void main() {
  group('TcpFramer (MBAP)', () {
    test('encodes and decodes MBAP header accurately', () {
      final pdu = Uint8List.fromList([0x03, 0x00, 0x00, 0x00, 0x0A]);
      final frame = TcpFramer.encode(transactionId: 0x001A, unitId: 0x01, pdu: pdu);
      expect(
        frame,
        equals(
          Uint8List.fromList([
            0x00, 0x1A, // Transaction ID
            0x00, 0x00, // Protocol ID
            0x00, 0x06, // Length = UnitID(1) + PDU(5)
            0x01, // Unit ID
            0x03, 0x00, 0x00, 0x00, 0x0A,
          ]),
        ),
      );

      final decoded = TcpFramer.decode(frame, expectedTransactionId: 0x001A);
      expect(decoded.transactionId, 0x001A);
      expect(decoded.protocolId, 0x0000);
      expect(decoded.lengthField, 6);
      expect(decoded.unitId, 1);
      expect(decoded.pdu, equals(pdu));
    });

    test('rejects mismatched transaction ID', () {
      final pdu = Uint8List.fromList([0x03, 0x02, 0x00, 0x01]);
      final frame = TcpFramer.encode(transactionId: 5, unitId: 1, pdu: pdu);
      expect(
        () => TcpFramer.decode(frame, expectedTransactionId: 6),
        throwsA(isA<ModbusProtocolError>()),
      );
    });

    test('reassembles fragmented TCP chunks', () {
      final pdu = Uint8List.fromList([0x03, 0x02, 0x12, 0x34]);
      final frame = TcpFramer.encode(transactionId: 42, unitId: 1, pdu: pdu);
      final acc = TcpStreamAccumulator();

      expect(acc.push(Uint8List.fromList(frame.sublist(0, 4))), isNull);
      expect(acc.push(Uint8List.fromList(frame.sublist(4, 8))), isNull);
      final done = acc.push(Uint8List.fromList(frame.sublist(8)), expectedTransactionId: 42);
      expect(done, isNotNull);
      expect(done!.pdu, equals(pdu));
    });
  });
}
