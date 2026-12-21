import 'package:flutter_test/flutter_test.dart';
import 'package:modbus_poll_mobile/protocol/addressing.dart';

void main() {
  group('ModbusAddressing', () {
    test('0-based maps directly to wire address', () {
      expect(ModbusAddressing.toWireAddress(0, AddressingMode.zeroBased), 0x0000);
      expect(ModbusAddressing.toWireAddress(10, AddressingMode.zeroBased), 0x000A);
      expect(ModbusAddressing.toDisplayAddress(0, AddressingMode.zeroBased), 0);
    });

    test('1-based offsets wire address by -1', () {
      expect(ModbusAddressing.toWireAddress(1, AddressingMode.oneBased), 0x0000);
      expect(ModbusAddressing.toWireAddress(11, AddressingMode.oneBased), 0x000A);
      expect(ModbusAddressing.toDisplayAddress(0, AddressingMode.oneBased), 1);
    });

    test('formats PLC notation for all read function codes', () {
      expect(ModbusAddressing.formatPlcNotation(0, ModbusFunctionCode.readCoils), '00001');
      expect(ModbusAddressing.formatPlcNotation(0, ModbusFunctionCode.readDiscreteInputs), '10001');
      expect(ModbusAddressing.formatPlcNotation(0, ModbusFunctionCode.readInputRegisters), '30001');
      expect(ModbusAddressing.formatPlcNotation(0, ModbusFunctionCode.readHoldingRegisters), '40001');
      expect(
        ModbusAddressing.formatPlcNotation(
          0,
          ModbusFunctionCode.readHoldingRegisters,
          sixDigit: true,
        ),
        '400001',
      );
    });

    test('formats wire hex sub-label', () {
      expect(ModbusAddressing.formatWireHex(0), '0x0000');
      expect(ModbusAddressing.formatWireHex(255), '0x00FF');
    });
  });
}
