import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Records timestamped register snapshots to CSV inside app storage and shares via Android share sheet.
class CsvDataLogger {
  File? _file;
  IOSink? _sink;
  int _rowCount = 0;

  bool get isRecording => _sink != null;
  int get rowCount => _rowCount;
  String? get currentPath => _file?.path;

  Future<String> start({
    required String tabName,
    required List<String> headers,
  }) async {
    await stop();
    final dir = await getApplicationDocumentsDirectory();
    final safeName = tabName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${dir.path}/modbus_${safeName}_$stamp.csv');
    final sink = file.openWrite(mode: FileMode.write);
    sink.writeln(['Timestamp', ...headers].map(_escape).join(','));
    _file = file;
    _sink = sink;
    _rowCount = 0;
    return file.path;
  }

  void appendRow(List<String> values) {
    final sink = _sink;
    if (sink == null) return;
    final ts = DateFormat('yyyy-MM-dd HH:mm:ss.SSS').format(DateTime.now());
    sink.writeln([ts, ...values].map(_escape).join(','));
    _rowCount++;
  }

  Future<String?> stop() async {
    final sink = _sink;
    final path = _file?.path;
    _sink = null;
    if (sink != null) {
      await sink.flush();
      await sink.close();
    }
    return path;
  }

  Future<void> shareLastFile() async {
    final path = _file?.path;
    if (path == null) return;
    final file = File(path);
    if (!await file.exists()) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        subject: 'Modbus CSV Data Log',
      ),
    );
  }

  static String _escape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
