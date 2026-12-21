import 'dart:typed_data';
import 'bitfield.dart';
import 'data_types.dart';
import 'scaling.dart';

/// Encodes and decodes 16-bit, 32-bit, 64-bit, floating-point, binary, hex, and ASCII
/// Modbus registers across all standard byte/word endianness orders.
class RegisterCodec {
  RegisterCodec._();

  /// Converts 2 Modbus 16-bit registers into 4 bytes in canonical Big-Endian (ABCD) order.
  static Uint8List _regsToBytes4(int r0, int r1, EndianOrder order) {
    final a = (r0 >> 8) & 0xFF;
    final b = r0 & 0xFF;
    final c = (r1 >> 8) & 0xFF;
    final d = r1 & 0xFF;

    return switch (order) {
      EndianOrder.abcd => Uint8List.fromList([a, b, c, d]),
      EndianOrder.cdab => Uint8List.fromList([c, d, a, b]),
      EndianOrder.badc => Uint8List.fromList([b, a, d, c]),
      EndianOrder.dcba => Uint8List.fromList([d, c, b, a]),
    };
  }

  /// Converts 4 canonical Big-Endian bytes back into 2 Modbus 16-bit registers.
  static List<int> _bytes4ToRegs(Uint8List be, EndianOrder order) {
    final b0 = be[0];
    final b1 = be[1];
    final b2 = be[2];
    final b3 = be[3];

    final wire = switch (order) {
      EndianOrder.abcd => [b0, b1, b2, b3],
      EndianOrder.cdab => [b2, b3, b0, b1],
      EndianOrder.badc => [b1, b0, b3, b2],
      EndianOrder.dcba => [b3, b2, b1, b0],
    };

    return [
      ((wire[0] & 0xFF) << 8) | (wire[1] & 0xFF),
      ((wire[2] & 0xFF) << 8) | (wire[3] & 0xFF),
    ];
  }

  /// Converts 4 Modbus 16-bit registers into 8 bytes in canonical Big-Endian order.
  static Uint8List _regsToBytes8(List<int> regs, EndianOrder order) {
    final raw = <int>[];
    for (var i = 0; i < 4; i++) {
      raw.add((regs[i] >> 8) & 0xFF);
      raw.add(regs[i] & 0xFF);
    }

    return switch (order) {
      EndianOrder.abcd => Uint8List.fromList(raw),
      EndianOrder.cdab => Uint8List.fromList([
          raw[6], raw[7], raw[4], raw[5], raw[2], raw[3], raw[0], raw[1],
        ]),
      EndianOrder.badc => Uint8List.fromList([
          raw[1], raw[0], raw[3], raw[2], raw[5], raw[4], raw[7], raw[6],
        ]),
      EndianOrder.dcba => Uint8List.fromList(raw.reversed.toList()),
    };
  }

  /// Converts 8 canonical Big-Endian bytes back into 4 Modbus 16-bit registers.
  static List<int> _bytes8ToRegs(Uint8List be, EndianOrder order) {
    final wire = switch (order) {
      EndianOrder.abcd => [
          be[0], be[1], be[2], be[3], be[4], be[5], be[6], be[7],
        ],
      EndianOrder.cdab => [
          be[6], be[7], be[4], be[5], be[2], be[3], be[0], be[1],
        ],
      EndianOrder.badc => [
          be[1], be[0], be[3], be[2], be[5], be[4], be[7], be[6],
        ],
      EndianOrder.dcba => be.reversed.toList(),
    };

    return [
      ((wire[0] & 0xFF) << 8) | (wire[1] & 0xFF),
      ((wire[2] & 0xFF) << 8) | (wire[3] & 0xFF),
      ((wire[4] & 0xFF) << 8) | (wire[5] & 0xFF),
      ((wire[6] & 0xFF) << 8) | (wire[7] & 0xFF),
    ];
  }

  // ---- Primitive Decoders ----

  static int decodeInt16(int reg) {
    final u = reg & 0xFFFF;
    return u >= 0x8000 ? u - 0x10000 : u;
  }

  static int decodeUint16(int reg) => reg & 0xFFFF;

  static String decodeHex16(int reg) =>
      '0x${(reg & 0xFFFF).toRadixString(16).toUpperCase().padLeft(4, '0')}';

  static int decodeInt32(int r0, int r1, EndianOrder order) {
    final be = _regsToBytes4(r0, r1, order);
    return ByteData.sublistView(be).getInt32(0, Endian.big);
  }

  static int decodeUint32(int r0, int r1, EndianOrder order) {
    final be = _regsToBytes4(r0, r1, order);
    return ByteData.sublistView(be).getUint32(0, Endian.big);
  }

  static double decodeFloat32(int r0, int r1, EndianOrder order) {
    final be = _regsToBytes4(r0, r1, order);
    return ByteData.sublistView(be).getFloat32(0, Endian.big);
  }

  static int decodeInt64(List<int> regs, EndianOrder order) {
    final be = _regsToBytes8(regs, order);
    return ByteData.sublistView(be).getInt64(0, Endian.big);
  }

  static BigInt decodeUint64(List<int> regs, EndianOrder order) {
    final be = _regsToBytes8(regs, order);
    var value = BigInt.zero;
    for (final b in be) {
      value = (value << 8) | BigInt.from(b & 0xFF);
    }
    return value;
  }

  static double decodeFloat64(List<int> regs, EndianOrder order) {
    final be = _regsToBytes8(regs, order);
    return ByteData.sublistView(be).getFloat64(0, Endian.big);
  }

  static String decodeAscii(
    List<int> regs, {
    bool swapBytes = false,
    bool stopAtNull = true,
  }) {
    final chars = <int>[];
    for (final r in regs) {
      final hi = (r >> 8) & 0xFF;
      final lo = r & 0xFF;
      final pair = swapBytes ? [lo, hi] : [hi, lo];
      for (final c in pair) {
        if (stopAtNull && c == 0) return String.fromCharCodes(chars);
        if (c >= 0x20 && c <= 0x7E) {
          chars.add(c);
        } else {
          chars.add(0x2E); // '.' for non-printable
        }
      }
    }
    return String.fromCharCodes(chars);
  }

  /// Decodes a single 16-bit register according to Radzio ASCII display options.
  static String decodeAsciiSingle(int reg, AsciiDisplayMode mode) {
    final hi = (reg >> 8) & 0xFF;
    final lo = reg & 0xFF;
    String printable(int c) => (c >= 0x20 && c <= 0x7E) ? String.fromCharCode(c) : '.';
    return switch (mode) {
      AsciiDisplayMode.oneCharPerReg => printable(lo),
      AsciiDisplayMode.twoCharPerReg => '${printable(hi)}${printable(lo)}',
      AsciiDisplayMode.twoCharPerRegSwap => '${printable(lo)}${printable(hi)}',
    };
  }

  // ---- Primitive Encoders ----

  static List<int> encodeInt16(int value) => [value & 0xFFFF];
  static List<int> encodeUint16(int value) => [value & 0xFFFF];

  static List<int> encodeInt32(int value, EndianOrder order) {
    final be = Uint8List(4);
    ByteData.sublistView(be).setInt32(0, value, Endian.big);
    return _bytes4ToRegs(be, order);
  }

  static List<int> encodeUint32(int value, EndianOrder order) {
    final be = Uint8List(4);
    ByteData.sublistView(be).setUint32(0, value, Endian.big);
    return _bytes4ToRegs(be, order);
  }

  static List<int> encodeFloat32(double value, EndianOrder order) {
    final be = Uint8List(4);
    ByteData.sublistView(be).setFloat32(0, value, Endian.big);
    return _bytes4ToRegs(be, order);
  }

  static List<int> encodeInt64(int value, EndianOrder order) {
    final be = Uint8List(8);
    ByteData.sublistView(be).setInt64(0, value, Endian.big);
    return _bytes8ToRegs(be, order);
  }

  static List<int> encodeUint64(BigInt value, EndianOrder order) {
    final be = Uint8List(8);
    var v = value;
    for (var i = 7; i >= 0; i--) {
      be[i] = (v & BigInt.from(0xFF)).toInt();
      v = v >> 8;
    }
    return _bytes8ToRegs(be, order);
  }

  static List<int> encodeFloat64(double value, EndianOrder order) {
    final be = Uint8List(8);
    ByteData.sublistView(be).setFloat64(0, value, Endian.big);
    return _bytes8ToRegs(be, order);
  }

  static List<int> encodeAscii(
    String text, {
    int? registerCount,
    bool swapBytes = false,
  }) {
    final bytes = List<int>.from(text.codeUnits.map((c) => c & 0x7F));
    final targetLen = registerCount != null
        ? registerCount * 2
        : (bytes.length.isEven ? bytes.length : bytes.length + 1);
    while (bytes.length < targetLen) {
      bytes.add(0);
    }
    final regs = <int>[];
    for (var i = 0; i < targetLen; i += 2) {
      final b0 = bytes[i];
      final b1 = bytes[i + 1];
      regs.add(swapBytes ? ((b1 << 8) | b0) : ((b0 << 8) | b1));
    }
    return regs;
  }

  // ---- High-level table formatter ----

  /// Formats a register slice starting at [startIndex] using [type], [order], and [scaling].
  static String formatValue({
    required List<int> registers,
    required int startIndex,
    required RegisterDataType type,
    required EndianOrder order,
    ScalingConfig scaling = const ScalingConfig(),
    int asciiRegisterCount = 1,
    bool swapAsciiBytes = false,
  }) {
    if (startIndex < 0 || startIndex >= registers.length) return '—';

    final needed = type == RegisterDataType.ascii ? asciiRegisterCount : type.registerCount;
    if (startIndex + needed > registers.length) {
      return '(need $needed reg)';
    }

    switch (type) {
      case RegisterDataType.boolean:
        return registers[startIndex] != 0 ? '1 (ON)' : '0 (OFF)';
      case RegisterDataType.binary16:
        return Bitfield16.formatGrouped(registers[startIndex]);
      case RegisterDataType.hex16:
        return decodeHex16(registers[startIndex]);
      case RegisterDataType.int16:
        final v = decodeInt16(registers[startIndex]);
        return scaling.enabled ? scaling.formatScaled(scaling.apply(v)) : '$v';
      case RegisterDataType.uint16:
        final v = decodeUint16(registers[startIndex]);
        return scaling.enabled ? scaling.formatScaled(scaling.apply(v)) : '$v';
      case RegisterDataType.int32:
        final v = decodeInt32(registers[startIndex], registers[startIndex + 1], order);
        return scaling.enabled ? scaling.formatScaled(scaling.apply(v)) : '$v';
      case RegisterDataType.uint32:
        final v = decodeUint32(registers[startIndex], registers[startIndex + 1], order);
        return scaling.enabled ? scaling.formatScaled(scaling.apply(v)) : '$v';
      case RegisterDataType.float32:
        final raw = decodeFloat32(registers[startIndex], registers[startIndex + 1], order);
        if (raw.isNaN || raw.isInfinite) return raw.toString();
        final v = scaling.apply(raw);
        return scaling.formatScaled(v);
      case RegisterDataType.int64:
        final v = decodeInt64(registers.sublist(startIndex, startIndex + 4), order);
        return scaling.enabled ? scaling.formatScaled(scaling.apply(v)) : '$v';
      case RegisterDataType.uint64:
        final v = decodeUint64(registers.sublist(startIndex, startIndex + 4), order);
        return scaling.enabled ? scaling.formatScaled(scaling.apply(v.toDouble())) : '$v';
      case RegisterDataType.float64:
        final raw = decodeFloat64(registers.sublist(startIndex, startIndex + 4), order);
        if (raw.isNaN || raw.isInfinite) return raw.toString();
        final v = scaling.apply(raw);
        return scaling.formatScaled(v);
      case RegisterDataType.ascii:
        return decodeAscii(
          registers.sublist(startIndex, startIndex + asciiRegisterCount),
          swapBytes: swapAsciiBytes,
        );
    }
  }
}
