import 'dart:io';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../protocol/modbus_models.dart';

class TrafficLogEntry {
  const TrafficLogEntry({
    required this.timestamp,
    required this.isTx,
    required this.hex,
    required this.byteCount,
    required this.protocolLabel,
    this.valid,
    this.note,
  });

  final DateTime timestamp;
  final bool isTx;
  final String hex;
  final int byteCount;
  final String protocolLabel;
  final bool? valid;
  final String? note;

  String get formattedLine {
    final ts = DateFormat('HH:mm:ss.SSS').format(timestamp);
    final dir = isTx ? 'TX' : 'RX';
    final status = valid == null ? '' : (valid! ? ' [OK]' : ' [ERR]');
    final noteText = (note == null || note!.isEmpty) ? '' : ' — $note';
    return '[$ts] $dir ($protocolLabel, $byteCount B)$status: $hex$noteText';
  }
}

class TrafficExporter {
  TrafficExporter._();

  static String buildTextDump(List<TrafficLogEntry> entries) {
    if (entries.isEmpty) return 'Tidak ada log trafik.';
    return entries.map((e) => e.formattedLine).join('\n');
  }

  static Future<String> exportAndShare(List<TrafficLogEntry> entries) async {
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${dir.path}/modbus_traffic_$stamp.txt');
    await file.writeAsString(buildTextDump(entries));
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Modbus Traffic Log ($stamp)',
      ),
    );
    return file.path;
  }

  static TrafficLogEntry create({
    required bool isTx,
    required Uint8List bytes,
    required String protocolLabel,
    bool? valid,
    String? note,
  }) {
    return TrafficLogEntry(
      timestamp: DateTime.now(),
      isTx: isTx,
      hex: bytesToHex(bytes),
      byteCount: bytes.length,
      protocolLabel: protocolLabel,
      valid: valid,
      note: note,
    );
  }
}
