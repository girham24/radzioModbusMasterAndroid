import 'package:flutter_test/flutter_test.dart';
import 'package:modbus_poll_mobile/domain/codec/data_types.dart';
import 'package:modbus_poll_mobile/domain/codec/register_codec.dart';

void main() {
  group('RegisterCodec', () {
    test('INT16 & UINT16', () {
      expect(RegisterCodec.decodeInt16(0xFFFF), -1);
      expect(RegisterCodec.decodeUint16(0xFFFF), 65535);
      expect(RegisterCodec.decodeInt16(0x8000), -32768);
      expect(RegisterCodec.encodeInt16(-1), [0xFFFF]);
    });

    test('INT32 & UINT32 round-trip across all endian orders', () {
      const value = -123456789;
      for (final order in EndianOrder.values) {
        final regs = RegisterCodec.encodeInt32(value, order);
        expect(RegisterCodec.decodeInt32(regs[0], regs[1], order), value);
      }
    });

    test('FLOAT32 round-trip across ABCD, CDAB, BADC, DCBA', () {
      const value = 23.5;
      for (final order in EndianOrder.values) {
        final regs = RegisterCodec.encodeFloat32(value, order);
        expect(RegisterCodec.decodeFloat32(regs[0], regs[1], order), closeTo(value, 1e-6));
      }
    });

    test('INT64, UINT64 & DOUBLE round-trip across all endian orders', () {
      const int64Val = -9876543210123;
      final uint64Val = BigInt.parse('18446744073709551000');
      const doubleVal = 123456.789012;

      for (final order in EndianOrder.values) {
        final iRegs = RegisterCodec.encodeInt64(int64Val, order);
        expect(RegisterCodec.decodeInt64(iRegs, order), int64Val);

        final uRegs = RegisterCodec.encodeUint64(uint64Val, order);
        expect(RegisterCodec.decodeUint64(uRegs, order), uint64Val);

        final dRegs = RegisterCodec.encodeFloat64(doubleVal, order);
        expect(RegisterCodec.decodeFloat64(dRegs, order), closeTo(doubleVal, 1e-9));
      }
    });

    test('ASCII decode & encode with optional byte swap and null termination', () {
      final regs = RegisterCodec.encodeAscii('PUMP', registerCount: 2);
      expect(RegisterCodec.decodeAscii(regs), 'PUMP');

      final swapped = RegisterCodec.encodeAscii('AB', registerCount: 1, swapBytes: true);
      expect(RegisterCodec.decodeAscii(swapped, swapBytes: true), 'AB');

      // Null terminated
      expect(RegisterCodec.decodeAscii([0x4F4B, 0x0000, 0x5859]), 'OK');
    });

    test('ASCII single-register Radzio display modes', () {
      const regAB = 0x4142; // 'A' (0x41), 'B' (0x42)
      expect(RegisterCodec.decodeAsciiSingle(regAB, AsciiDisplayMode.oneCharPerReg), 'B');
      expect(RegisterCodec.decodeAsciiSingle(regAB, AsciiDisplayMode.twoCharPerReg), 'AB');
      expect(RegisterCodec.decodeAsciiSingle(regAB, AsciiDisplayMode.twoCharPerRegSwap), 'BA');
    });
  });
}
