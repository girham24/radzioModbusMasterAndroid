import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../domain/codec/data_types.dart';
import '../domain/codec/register_codec.dart';
import '../domain/codec/scaling.dart';
import '../protocol/addressing.dart';
import '../protocol/modbus_exception.dart';
import '../protocol/modbus_models.dart';
import '../protocol/modbus_pdu.dart';
import '../services/csv_logger.dart';
import '../services/traffic_logger.dart';
import '../services/workspace_store.dart';
import '../transport/loopback_transport.dart';
import '../transport/modbus_transport.dart';
import '../transport/rtu_over_tcp_transport.dart';
import '../transport/tcp_transport.dart';
import '../transport/usb_serial_transport.dart';
import 'app_models.dart';

final appControllerProvider =
    NotifierProvider<AppController, AppState>(AppController.new);

class AppController extends Notifier<AppState> {
  static const int _maxTrafficEntries = 300;

  ModbusTransport? _transport;
  StreamSubscription<String>? _disconnectSub;
  final CsvDataLogger _csvLogger = CsvDataLogger();
  bool _busy = false;
  Timer? _pollTimer;
  int _roundRobinCursor = 0;
  DateTime? _statsStartAt;

  @override
  AppState build() {
    ref.onDispose(_cleanup);
    return const AppState(
      tabs: [
        PollTabState(
          id: 'tab_noname_1',
          title: 'NONAME1',
          unitId: 1,
          functionCode: ModbusFunctionCode.readCoils,
          addressingMode: AddressingMode.zeroBased,
          startAddress: 0,
          quantity: 10,
          defaultDataType: RegisterDataType.boolean,
        ),
        PollTabState(
          id: 'tab_holding_1',
          title: 'NONAME2',
          unitId: 1,
          functionCode: ModbusFunctionCode.readHoldingRegisters,
          addressingMode: AddressingMode.zeroBased,
          startAddress: 0,
          quantity: 20,
          defaultDataType: RegisterDataType.uint16,
        ),
      ],
    );
  }

  void _cleanup() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _disconnectSub?.cancel();
    _transport?.dispose();
    _csvLogger.stop();
  }

  // ---- Appearance & Preferences ----

  void toggleDarkMode() {
    state = state.copyWith(darkMode: !state.darkMode);
  }

  Future<void> toggleKeepScreenOn() async {
    final next = !state.keepScreenOn;
    state = state.copyWith(keepScreenOn: next);
    await _syncWakelock();
  }

  Future<void> _syncWakelock() async {
    try {
      if (state.keepScreenOn && state.polling && !state.paused) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Ignore on unsupported platforms / unit tests.
    }
  }

  void updateVisibleColumns(VisibleColumns cols) {
    state = state.copyWith(visibleColumns: cols);
  }

  // ---- Connection & USB Serial ----

  void updateProfile(ConnectionProfile profile) {
    state = state.copyWith(profile: profile);
  }

  Future<void> refreshUsbDevices() async {
    try {
      final devices = await UsbSerialNativeClient.listDevices();
      if (!ref.mounted) return;
      var profile = state.profile;
      if (devices.isNotEmpty && profile.selectedDeviceId == null) {
        final first = devices.first;
        profile = profile.copyWith(
          selectedDeviceId: first.deviceId,
          selectedDeviceLabel: '${first.productName} (${first.driver})',
        );
      }
      state = state.copyWith(
        usbDevices: devices,
        profile: profile,
        statusMessage: devices.isEmpty
            ? 'Tidak ada adapter USB Serial terdeteksi.'
            : '${devices.length} adapter USB Serial terdeteksi.',
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(statusMessage: 'Gagal membaca USB: $e');
    }
  }

  Future<void> requestUsbPermission(UsbDeviceInfo device) async {
    try {
      final granted = await UsbSerialNativeClient.requestPermission(device.deviceId);
      if (!ref.mounted) return;
      await refreshUsbDevices();
      state = state.copyWith(
        statusMessage: granted
            ? 'Izin USB diberikan untuk ${device.productName}.'
            : 'Izin USB ditolak untuk ${device.productName}.',
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(statusMessage: 'Error izin USB: $e');
    }
  }

  Future<void> connect() async {
    if (state.connecting) return;
    await disconnect();

    state = state.copyWith(
      connecting: true,
      clearException: true,
      statusMessage: 'Menghubungkan ke ${state.profile.summary}...',
    );

    final p = state.profile;
    final ModbusTransport transport;
    switch (p.mode) {
      case ConnectionMode.tcp:
        transport = TcpModbusTransport(host: p.host.trim(), port: p.port);
      case ConnectionMode.rtuOverTcp:
        transport = RtuOverTcpTransport(host: p.host.trim(), port: p.port);
      case ConnectionMode.usbSerial:
        if (p.selectedDeviceId == null) {
          state = state.copyWith(
            connecting: false,
            statusMessage: 'Pilih adapter USB Serial terlebih dahulu.',
          );
          return;
        }
        transport = UsbSerialModbusTransport(
          deviceId: p.selectedDeviceId!,
          deviceLabel: p.selectedDeviceLabel,
          baudRate: p.baudRate,
          dataBits: p.dataBits,
          stopBits: p.stopBits,
          parity: p.parity,
          dtr: p.dtr,
          rts: p.rts,
          turnaroundDelayMs: p.turnaroundDelayMs,
        );
      case ConnectionMode.loopback:
        transport = LoopbackModbusTransport();
    }

    try {
      await transport.connect();
      if (!ref.mounted) {
        await transport.dispose();
        return;
      }
      _transport = transport;
      _disconnectSub = transport.disconnectEvents.listen((reason) {
        if (!ref.mounted) return;
        stopPolling();
        state = state.copyWith(
          connected: false,
          connecting: false,
          statusMessage: reason,
        );
      });

      state = state.copyWith(
        connected: true,
        connecting: false,
        statusMessage: 'Terhubung: ${transport.name}',
      );
    } catch (e) {
      await transport.dispose();
      if (!ref.mounted) return;
      state = state.copyWith(
        connected: false,
        connecting: false,
        errCount: state.errCount + 1,
        statusMessage: 'Gagal terhubung: $e',
      );
    }
  }

  Future<void> disconnect() async {
    stopPolling();
    await _disconnectSub?.cancel();
    _disconnectSub = null;
    final old = _transport;
    _transport = null;
    if (old != null) {
      await old.dispose();
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      connected: false,
      connecting: false,
      statusMessage: 'Terputus.',
    );
  }

  // ---- Tabs & Definitions ----

  void selectTab(int index) {
    if (index < 0 || index >= state.tabs.length) return;
    state = state.copyWith(activeTabIndex: index);
  }

  void addTab(PollTabState tab) {
    final next = [...state.tabs, tab];
    state = state.copyWith(tabs: next, activeTabIndex: next.length - 1);
  }

  void removeTab(int index) {
    if (state.tabs.length <= 1 || index < 0 || index >= state.tabs.length) return;
    final next = [...state.tabs]..removeAt(index);
    final newIdx = state.activeTabIndex.clamp(0, next.length - 1);
    state = state.copyWith(tabs: next, activeTabIndex: newIdx);
  }

  void updateActiveTab(PollTabState updated) {
    final idx = state.activeTabIndex;
    if (idx < 0 || idx >= state.tabs.length) return;
    final next = [...state.tabs];
    next[idx] = updated;
    state = state.copyWith(tabs: next);
  }

  void updateRowMetadata(int rowIndex, RowMetadata metadata) {
    final tab = state.activeTab;
    if (tab == null) return;
    final nextMeta = Map<int, RowMetadata>.from(tab.rowMetadata);
    nextMeta[rowIndex] = metadata;
    updateActiveTab(tab.copyWith(rowMetadata: nextMeta));
  }

  void resetStats() {
    _statsStartAt = null;
    state = state.copyWith(
      txCount: 0,
      rxCount: 0,
      errCount: 0,
      txBytes: 0,
      rxBytes: 0,
      txKbps: 0.0,
      rxKbps: 0.0,
      clearException: true,
    );
  }

  // ---- Polling Engine (Single Scheduler Queue) ----

  Future<void> readOnceActiveTab() async {
    final tab = state.activeTab;
    if (tab == null) return;
    if (!state.connected) {
      state = state.copyWith(statusMessage: 'Belum terhubung. Tekan Connect dulu.');
      return;
    }
    await _pollSingleTab(tab);
  }

  void startPolling() {
    if (!state.connected) {
      state = state.copyWith(statusMessage: 'Belum terhubung. Tekan Connect dulu.');
      return;
    }
    final active = state.activeTab;
    final rateMs = (active?.scanRateMs ?? 1000).clamp(100, 60000);
    _pollTimer?.cancel();
    state = state.copyWith(
      polling: true,
      paused: false,
      statusMessage: 'Polling aktif (${rateMs} ms)...',
    );
    _syncWakelock();
    _pollTimer = Timer.periodic(Duration(milliseconds: rateMs), (_) {
      if (!state.polling || state.paused || _busy) return;
      _pollNextInQueue();
    });
    _pollNextInQueue();
  }

  void togglePause() {
    if (!state.polling) return;
    final next = !state.paused;
    state = state.copyWith(
      paused: next,
      statusMessage: next ? 'Polling dijeda (Paused).' : 'Polling dilanjutkan.',
    );
    _syncWakelock();
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (state.polling || state.paused) {
      state = state.copyWith(
        polling: false,
        paused: false,
        statusMessage: state.connected ? 'Polling berhenti (Connected).' : 'Terputus.',
      );
    }
    _syncWakelock();
  }

  Future<void> _pollNextInQueue() async {
    if (state.tabs.isEmpty || _busy) return;
    final idx = _roundRobinCursor % state.tabs.length;
    _roundRobinCursor = (idx + 1) % state.tabs.length;
    await _pollSingleTab(state.tabs[idx]);
  }

  Future<void> _pollSingleTab(PollTabState tab) async {
    final transport = _transport;
    if (transport == null || _busy) return;
    _busy = true;

    try {
      final startWire = ModbusAddressing.toWireAddress(
        tab.startAddress,
        tab.addressingMode,
      );
      final requests = tab.autoChunk
          ? ModbusPduCodec.buildChunkedReadRequests(
              unitId: tab.unitId,
              functionCode: tab.functionCode,
              startWireAddress: startWire,
              totalQuantity: tab.quantity,
            )
          : [
              ModbusPduCodec.buildReadRequest(
                unitId: tab.unitId,
                functionCode: tab.functionCode,
                startWireAddress: startWire,
                quantity: tab.quantity,
              ),
            ];

      final allRegs = <int>[];
      final allCoils = <bool>[];
      final timeout = Duration(milliseconds: tab.timeoutMs.clamp(100, 15000));

      for (final req in requests) {
        final response = await _executeWithRetry(
          transport: transport,
          request: req,
          timeout: timeout,
          retryCount: tab.retryCount,
        );
        if (tab.functionCode.isBitAccess) {
          allCoils.addAll(response.coils);
        } else {
          allRegs.addAll(response.registers);
        }
      }

      if (!ref.mounted) return;
      final tabIdx = state.tabs.indexWhere((t) => t.id == tab.id);
      if (tabIdx == -1) return;
      final current = state.tabs[tabIdx];
      final changed = <int>{};

      if (tab.functionCode.isBitAccess) {
        for (var i = 0; i < allCoils.length; i++) {
          if (i < current.coils.length && current.coils[i] != allCoils[i]) {
            changed.add(i);
          }
        }
      } else {
        for (var i = 0; i < allRegs.length; i++) {
          if (i < current.registers.length && current.registers[i] != allRegs[i]) {
            changed.add(i);
          }
        }
      }

      final updated = current.copyWith(
        registers: tab.functionCode.isBitAccess ? current.registers : allRegs,
        coils: tab.functionCode.isBitAccess ? allCoils : current.coils,
        changedIndices: changed,
        lastUpdatedAt: DateTime.now(),
        clearLastError: true,
      );

      final nextTabs = [...state.tabs];
      nextTabs[tabIdx] = updated;

      if (_csvLogger.isRecording && tabIdx == state.activeTabIndex) {
        _logSnapshotToCsv(updated);
      }

      state = state.copyWith(
        tabs: nextTabs,
        clearException: true,
        csvRowCount: _csvLogger.rowCount,
        statusMessage: 'OK • ${tab.title} (${tab.functionCode.shortLabel})',
      );
    } on ModbusProtocolError catch (e) {
      if (!ref.mounted) return;
      final tabIdx = state.tabs.indexWhere((t) => t.id == tab.id);
      final nextTabs = [...state.tabs];
      if (tabIdx != -1) {
        nextTabs[tabIdx] = nextTabs[tabIdx].copyWith(lastError: e.message);
      }
      state = state.copyWith(
        tabs: nextTabs,
        errCount: state.errCount + 1,
        lastExceptionLabel: e.exception != null
            ? 'EX ${e.exception!.codeHex}: ${e.exception!.name}'
            : e.kind.name.toUpperCase(),
        statusMessage: e.message,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        errCount: state.errCount + 1,
        statusMessage: 'Error: $e',
      );
    } finally {
      _busy = false;
    }
  }

  Future<ModbusResponse> _executeWithRetry({
    required ModbusTransport transport,
    required ModbusRequest request,
    required Duration timeout,
    required int retryCount,
  }) async {
    Object? lastErr;
    final attempts = (retryCount.clamp(0, 5)) + 1;
    for (var attempt = 0; attempt < attempts; attempt++) {
      try {
        state = state.copyWith(txCount: state.txCount + 1);
        final res = await transport.execute(
          request,
          timeout: timeout,
          onTraffic: _recordTraffic,
        );
        state = state.copyWith(rxCount: state.rxCount + 1);
        return res;
      } catch (e) {
        lastErr = e;
        if (e is ModbusProtocolError && e.kind == ModbusErrorKind.exception) {
          rethrow; // Do not retry Modbus exceptions
        }
        if (e is ModbusProtocolError && e.kind == ModbusErrorKind.disconnected) {
          rethrow;
        }
      }
    }
    throw lastErr ??
        const ModbusProtocolError(
          kind: ModbusErrorKind.ioError,
          message: 'Request gagal setelah retry.',
        );
  }

  // ---- Write Operations ----

  Future<String?> writeCoil({
    required int wireAddress,
    required bool value,
  }) async {
    final tab = state.activeTab;
    final transport = _transport;
    if (tab == null || transport == null || !state.connected) {
      return 'Tidak terhubung.';
    }
    final req = ModbusPduCodec.buildWriteSingleCoil(
      unitId: tab.unitId,
      wireAddress: wireAddress,
      value: value,
    );
    return _performWrite(req, tab);
  }

  Future<String?> writeRegisters({
    required int wireAddress,
    required List<int> values,
    bool forceMultiple = false,
  }) async {
    final tab = state.activeTab;
    final transport = _transport;
    if (tab == null || transport == null || !state.connected) {
      return 'Tidak terhubung.';
    }
    final req = (!forceMultiple && values.length == 1)
        ? ModbusPduCodec.buildWriteSingleRegister(
            unitId: tab.unitId,
            wireAddress: wireAddress,
            value: values.first,
          )
        : ModbusPduCodec.buildWriteMultipleRegisters(
            unitId: tab.unitId,
            startWireAddress: wireAddress,
            values: values,
          );
    return _performWrite(req, tab);
  }

  Future<String?> _performWrite(ModbusRequest req, PollTabState tab) async {
    final transport = _transport;
    if (transport == null) return 'Tidak terhubung.';

    // Wait briefly if a poll is in flight
    var guard = 0;
    while (_busy && guard < 20) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      guard++;
    }
    _busy = true;
    try {
      await _executeWithRetry(
        transport: transport,
        request: req,
        timeout: Duration(milliseconds: tab.timeoutMs.clamp(100, 15000)),
        retryCount: 0,
      );
      if (!ref.mounted) return null;
      state = state.copyWith(
        statusMessage: 'Write ${req.functionCode.shortLabel} berhasil.',
      );
      return null;
    } on ModbusProtocolError catch (e) {
      if (!ref.mounted) return e.message;
      state = state.copyWith(
        errCount: state.errCount + 1,
        lastExceptionLabel: e.exception != null
            ? 'EX ${e.exception!.codeHex}: ${e.exception!.name}'
            : e.kind.name.toUpperCase(),
        statusMessage: 'Write gagal: ${e.message}',
      );
      return e.message;
    } finally {
      _busy = false;
    }
  }

  // ---- Traffic Monitor ----

  void _recordTraffic({
    required bool isTx,
    required Uint8List bytes,
    required String protocolLabel,
    bool? valid,
    String? note,
  }) {
    if (!ref.mounted) return;
    _statsStartAt ??= DateTime.now();
    final elapsedSec = DateTime.now().difference(_statsStartAt!).inMilliseconds / 1000.0;
    final nextTxBytes = state.txBytes + (isTx ? bytes.length : 0);
    final nextRxBytes = state.rxBytes + (isTx ? 0 : bytes.length);
    final safeSec = elapsedSec < 0.25 ? 0.25 : elapsedSec;
    final txKbps = (nextTxBytes / 1024.0) / safeSec;
    final rxKbps = (nextRxBytes / 1024.0) / safeSec;

    if (state.trafficPaused) {
      state = state.copyWith(
        txBytes: nextTxBytes,
        rxBytes: nextRxBytes,
        txKbps: txKbps,
        rxKbps: rxKbps,
      );
      return;
    }

    final entry = TrafficExporter.create(
      isTx: isTx,
      bytes: bytes,
      protocolLabel: protocolLabel,
      valid: valid,
      note: note,
    );
    final updated = [entry, ...state.trafficLogs];
    if (updated.length > _maxTrafficEntries) {
      updated.removeRange(_maxTrafficEntries, updated.length);
    }
    state = state.copyWith(
      trafficLogs: updated,
      txBytes: nextTxBytes,
      rxBytes: nextRxBytes,
      txKbps: txKbps,
      rxKbps: rxKbps,
    );
  }

  void toggleTrafficPause() {
    state = state.copyWith(trafficPaused: !state.trafficPaused);
  }

  void clearTraffic() {
    state = state.copyWith(trafficLogs: const []);
  }

  // ---- CSV Logging ----

  Future<void> toggleCsvRecording() async {
    if (_csvLogger.isRecording) {
      final path = await _csvLogger.stop();
      if (!ref.mounted) return;
      state = state.copyWith(
        csvRecording: false,
        statusMessage: 'CSV disimpan: ${path ?? '-'}',
      );
      return;
    }
    final tab = state.activeTab;
    if (tab == null) return;
    final headers = List<String>.generate(tab.quantity, (i) {
      final wire = tab.startWireAddress + i;
      final addr = ModbusAddressing.formatTableAddress(
        wireAddress: wire,
        mode: tab.addressingMode,
        functionCode: tab.functionCode,
        showPlcNotation: tab.showPlcNotation,
        sixDigitPlc: tab.sixDigitPlc,
      );
      final alias = tab.rowMetadata[i]?.alias.trim() ?? '';
      return alias.isEmpty ? 'Addr_$addr' : '$alias($addr)';
    });
    await _csvLogger.start(tabName: tab.title, headers: headers);
    if (!ref.mounted) return;
    state = state.copyWith(
      csvRecording: true,
      csvRowCount: 0,
      statusMessage: 'Rekam CSV aktif untuk ${tab.title}.',
    );
  }

  Future<void> shareCsvFile() async {
    await _csvLogger.shareLastFile();
  }

  void _logSnapshotToCsv(PollTabState tab) {
    final values = List<String>.generate(tab.quantity, (i) {
      if (tab.functionCode.isBitAccess) {
        return i < tab.coils.length ? (tab.coils[i] ? '1' : '0') : '';
      }
      if (i >= tab.registers.length) return '';
      final meta = tab.rowMetadata[i];
      return RegisterCodec.formatValue(
        registers: tab.registers,
        startIndex: i,
        type: meta?.dataTypeOverride ?? tab.defaultDataType,
        order: meta?.endianOverride ?? tab.endianOrder,
        scaling: meta?.scaling ?? const ScalingConfig(),
        asciiRegisterCount: meta?.asciiRegisterCount ?? 2,
        swapAsciiBytes: meta?.swapAsciiBytes ?? false,
      );
    });
    _csvLogger.appendRow(values);
  }

  // ---- Workspace Save / Load ----

  Future<void> saveWorkspace(String name) async {
    final payload = {
      'profile': state.profile.toJson(),
      'tabs': state.tabs.map((t) => t.toJson()).toList(),
    };
    await WorkspaceStore.saveWorkspace(name, payload);
    if (!ref.mounted) return;
    state = state.copyWith(statusMessage: 'Workspace "$name" tersimpan.');
  }

  Future<void> loadWorkspace(String name) async {
    final payload = await WorkspaceStore.loadWorkspace(name);
    if (payload == null || !ref.mounted) return;
    final profileJson = payload['profile'];
    final tabsRaw = payload['tabs'];
    final tabs = <PollTabState>[];
    if (tabsRaw is List) {
      for (final item in tabsRaw) {
        if (item is Map) {
          tabs.add(PollTabState.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    state = state.copyWith(
      profile: profileJson is Map
          ? ConnectionProfile.fromJson(Map<String, dynamic>.from(profileJson))
          : state.profile,
      tabs: tabs.isEmpty ? state.tabs : tabs,
      activeTabIndex: 0,
      statusMessage: 'Workspace "$name" dimuat.',
    );
  }
}
