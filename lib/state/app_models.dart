import '../domain/codec/data_types.dart';
import '../domain/codec/scaling.dart';
import '../protocol/addressing.dart';
import '../services/traffic_logger.dart';
import '../transport/modbus_transport.dart';

/// Column visibility preferences for the register table.
class VisibleColumns {
  const VisibleColumns({
    this.alias = true,
    this.address = true,
    this.rawHex = true,
    this.value = true,
  });

  final bool alias;
  final bool address;
  final bool rawHex;
  final bool value;

  VisibleColumns copyWith({
    bool? alias,
    bool? address,
    bool? rawHex,
    bool? value,
  }) =>
      VisibleColumns(
        alias: alias ?? this.alias,
        address: address ?? this.address,
        rawHex: rawHex ?? this.rawHex,
        value: value ?? this.value,
      );
}

/// Per-row user customization (alias, type override, endian override, scaling).
class RowMetadata {
  const RowMetadata({
    this.alias = '',
    this.dataTypeOverride,
    this.endianOverride,
    this.scaling = const ScalingConfig(),
    this.asciiRegisterCount = 2,
    this.swapAsciiBytes = false,
  });

  final String alias;
  final RegisterDataType? dataTypeOverride;
  final EndianOrder? endianOverride;
  final ScalingConfig scaling;
  final int asciiRegisterCount;
  final bool swapAsciiBytes;

  RowMetadata copyWith({
    String? alias,
    RegisterDataType? dataTypeOverride,
    bool clearDataTypeOverride = false,
    EndianOrder? endianOverride,
    bool clearEndianOverride = false,
    ScalingConfig? scaling,
    int? asciiRegisterCount,
    bool? swapAsciiBytes,
  }) =>
      RowMetadata(
        alias: alias ?? this.alias,
        dataTypeOverride:
            clearDataTypeOverride ? null : (dataTypeOverride ?? this.dataTypeOverride),
        endianOverride:
            clearEndianOverride ? null : (endianOverride ?? this.endianOverride),
        scaling: scaling ?? this.scaling,
        asciiRegisterCount: asciiRegisterCount ?? this.asciiRegisterCount,
        swapAsciiBytes: swapAsciiBytes ?? this.swapAsciiBytes,
      );

  Map<String, dynamic> toJson() => {
        'alias': alias,
        'dataTypeOverride': dataTypeOverride?.name,
        'endianOverride': endianOverride?.name,
        'scaling': scaling.toJson(),
        'asciiRegisterCount': asciiRegisterCount,
        'swapAsciiBytes': swapAsciiBytes,
      };

  factory RowMetadata.fromJson(Map<String, dynamic> json) => RowMetadata(
        alias: (json['alias'] as String?) ?? '',
        dataTypeOverride: _enumByName(RegisterDataType.values, json['dataTypeOverride']),
        endianOverride: _enumByName(EndianOrder.values, json['endianOverride']),
        scaling: json['scaling'] is Map
            ? ScalingConfig.fromJson(Map<String, dynamic>.from(json['scaling'] as Map))
            : const ScalingConfig(),
        asciiRegisterCount: (json['asciiRegisterCount'] as num?)?.toInt() ?? 2,
        swapAsciiBytes: (json['swapAsciiBytes'] as bool?) ?? false,
      );
}

/// Connection profile (TCP, USB Serial, RTU over TCP, or optional Loopback).
class ConnectionProfile {
  const ConnectionProfile({
    this.mode = ConnectionMode.usbSerial,
    this.host = '192.168.1.100',
    this.port = 502,
    this.baudRate = 9600,
    this.dataBits = 8,
    this.stopBits = SerialStopBits.one,
    this.parity = SerialParity.none,
    this.dtr = false,
    this.rts = false,
    this.turnaroundDelayMs = 10,
    this.selectedDeviceId,
    this.selectedDeviceLabel = 'Belum dipilih',
  });

  final ConnectionMode mode;
  final String host;
  final int port;
  final int baudRate;
  final int dataBits;
  final SerialStopBits stopBits;
  final SerialParity parity;
  final bool dtr;
  final bool rts;
  final int turnaroundDelayMs;
  final int? selectedDeviceId;
  final String selectedDeviceLabel;

  String get summary => switch (mode) {
        ConnectionMode.tcp => 'TCP $host:$port',
        ConnectionMode.rtuOverTcp => 'RTU/TCP $host:$port',
        ConnectionMode.usbSerial =>
          'USB $selectedDeviceLabel • $baudRate ${dataBits}${parity.name[0].toUpperCase()}${stopBits.label}',
        ConnectionMode.loopback => 'Simulasi / Loopback (Offline)',
      };

  ConnectionProfile copyWith({
    ConnectionMode? mode,
    String? host,
    int? port,
    int? baudRate,
    int? dataBits,
    SerialStopBits? stopBits,
    SerialParity? parity,
    bool? dtr,
    bool? rts,
    int? turnaroundDelayMs,
    int? selectedDeviceId,
    String? selectedDeviceLabel,
  }) =>
      ConnectionProfile(
        mode: mode ?? this.mode,
        host: host ?? this.host,
        port: port ?? this.port,
        baudRate: baudRate ?? this.baudRate,
        dataBits: dataBits ?? this.dataBits,
        stopBits: stopBits ?? this.stopBits,
        parity: parity ?? this.parity,
        dtr: dtr ?? this.dtr,
        rts: rts ?? this.rts,
        turnaroundDelayMs: turnaroundDelayMs ?? this.turnaroundDelayMs,
        selectedDeviceId: selectedDeviceId ?? this.selectedDeviceId,
        selectedDeviceLabel: selectedDeviceLabel ?? this.selectedDeviceLabel,
      );

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'host': host,
        'port': port,
        'baudRate': baudRate,
        'dataBits': dataBits,
        'stopBits': stopBits.name,
        'parity': parity.name,
        'dtr': dtr,
        'rts': rts,
        'turnaroundDelayMs': turnaroundDelayMs,
      };

  factory ConnectionProfile.fromJson(Map<String, dynamic> json) => ConnectionProfile(
        mode: _enumByName(ConnectionMode.values, json['mode']) ?? ConnectionMode.usbSerial,
        host: (json['host'] as String?) ?? '192.168.1.100',
        port: (json['port'] as num?)?.toInt() ?? 502,
        baudRate: (json['baudRate'] as num?)?.toInt() ?? 9600,
        dataBits: (json['dataBits'] as num?)?.toInt() ?? 8,
        stopBits: _enumByName(SerialStopBits.values, json['stopBits']) ?? SerialStopBits.one,
        parity: _enumByName(SerialParity.values, json['parity']) ?? SerialParity.none,
        dtr: (json['dtr'] as bool?) ?? false,
        rts: (json['rts'] as bool?) ?? false,
        turnaroundDelayMs: (json['turnaroundDelayMs'] as num?)?.toInt() ?? 10,
      );
}

/// Configuration & live data for one Modbus Poll tab/window.
class PollTabState {
  const PollTabState({
    required this.id,
    required this.title,
    this.unitId = 1,
    this.functionCode = ModbusFunctionCode.readHoldingRegisters,
    this.addressingMode = AddressingMode.zeroBased,
    this.showPlcNotation = false,
    this.sixDigitPlc = false,
    this.showWireHexSublabel = true,
    this.startAddress = 0,
    this.quantity = 10,
    this.scanRateMs = 1000,
    this.timeoutMs = 1000,
    this.retryCount = 1,
    this.autoChunk = true,
    this.defaultDataType = RegisterDataType.uint16,
    this.endianOrder = EndianOrder.abcd,
    this.asciiEnabled = false,
    this.asciiDisplayMode = AsciiDisplayMode.oneCharPerReg,
    this.registers = const [],
    this.coils = const [],
    this.changedIndices = const {},
    this.rowMetadata = const {},
    this.lastUpdatedAt,
    this.lastError,
  });

  final String id;
  final String title;
  final int unitId;
  final ModbusFunctionCode functionCode;
  final AddressingMode addressingMode;
  final bool showPlcNotation;
  final bool sixDigitPlc;
  final bool showWireHexSublabel;
  final int startAddress;
  final int quantity;
  final int scanRateMs;
  final int timeoutMs;
  final int retryCount;
  final bool autoChunk;
  final RegisterDataType defaultDataType;
  final EndianOrder endianOrder;
  final bool asciiEnabled;
  final AsciiDisplayMode asciiDisplayMode;
  final List<int> registers;
  final List<bool> coils;
  final Set<int> changedIndices;
  final Map<int, RowMetadata> rowMetadata;
  final DateTime? lastUpdatedAt;
  final String? lastError;

  int get startWireAddress {
    try {
      return ModbusAddressing.toWireAddress(startAddress, addressingMode);
    } catch (_) {
      return 0;
    }
  }

  PollTabState copyWith({
    String? title,
    int? unitId,
    ModbusFunctionCode? functionCode,
    AddressingMode? addressingMode,
    bool? showPlcNotation,
    bool? sixDigitPlc,
    bool? showWireHexSublabel,
    int? startAddress,
    int? quantity,
    int? scanRateMs,
    int? timeoutMs,
    int? retryCount,
    bool? autoChunk,
    RegisterDataType? defaultDataType,
    EndianOrder? endianOrder,
    bool? asciiEnabled,
    AsciiDisplayMode? asciiDisplayMode,
    List<int>? registers,
    List<bool>? coils,
    Set<int>? changedIndices,
    Map<int, RowMetadata>? rowMetadata,
    DateTime? lastUpdatedAt,
    String? lastError,
    bool clearLastError = false,
  }) =>
      PollTabState(
        id: id,
        title: title ?? this.title,
        unitId: unitId ?? this.unitId,
        functionCode: functionCode ?? this.functionCode,
        addressingMode: addressingMode ?? this.addressingMode,
        showPlcNotation: showPlcNotation ?? this.showPlcNotation,
        sixDigitPlc: sixDigitPlc ?? this.sixDigitPlc,
        showWireHexSublabel: showWireHexSublabel ?? this.showWireHexSublabel,
        startAddress: startAddress ?? this.startAddress,
        quantity: quantity ?? this.quantity,
        scanRateMs: scanRateMs ?? this.scanRateMs,
        timeoutMs: timeoutMs ?? this.timeoutMs,
        retryCount: retryCount ?? this.retryCount,
        autoChunk: autoChunk ?? this.autoChunk,
        defaultDataType: defaultDataType ?? this.defaultDataType,
        endianOrder: endianOrder ?? this.endianOrder,
        asciiEnabled: asciiEnabled ?? this.asciiEnabled,
        asciiDisplayMode: asciiDisplayMode ?? this.asciiDisplayMode,
        registers: registers ?? this.registers,
        coils: coils ?? this.coils,
        changedIndices: changedIndices ?? this.changedIndices,
        rowMetadata: rowMetadata ?? this.rowMetadata,
        lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
        lastError: clearLastError ? null : (lastError ?? this.lastError),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'unitId': unitId,
        'functionCode': functionCode.code,
        'addressingMode': addressingMode.name,
        'showPlcNotation': showPlcNotation,
        'sixDigitPlc': sixDigitPlc,
        'showWireHexSublabel': showWireHexSublabel,
        'startAddress': startAddress,
        'quantity': quantity,
        'scanRateMs': scanRateMs,
        'timeoutMs': timeoutMs,
        'retryCount': retryCount,
        'autoChunk': autoChunk,
        'defaultDataType': defaultDataType.name,
        'endianOrder': endianOrder.name,
        'asciiEnabled': asciiEnabled,
        'asciiDisplayMode': asciiDisplayMode.name,
        'rowMetadata': rowMetadata.map((k, v) => MapEntry('$k', v.toJson())),
      };

  factory PollTabState.fromJson(Map<String, dynamic> json) {
    final metaRaw = json['rowMetadata'];
    final meta = <int, RowMetadata>{};
    if (metaRaw is Map) {
      metaRaw.forEach((key, value) {
        final idx = int.tryParse('$key');
        if (idx != null && value is Map) {
          meta[idx] = RowMetadata.fromJson(Map<String, dynamic>.from(value));
        }
      });
    }
    return PollTabState(
      id: (json['id'] as String?) ?? 'tab_${DateTime.now().microsecondsSinceEpoch}',
      title: (json['title'] as String?) ?? 'Poll Tab',
      unitId: (json['unitId'] as num?)?.toInt() ?? 1,
      functionCode: ModbusFunctionCode.fromCode((json['functionCode'] as num?)?.toInt() ?? 3) ??
          ModbusFunctionCode.readHoldingRegisters,
      addressingMode:
          _enumByName(AddressingMode.values, json['addressingMode']) ?? AddressingMode.zeroBased,
      showPlcNotation: (json['showPlcNotation'] as bool?) ?? false,
      sixDigitPlc: (json['sixDigitPlc'] as bool?) ?? false,
      showWireHexSublabel: (json['showWireHexSublabel'] as bool?) ?? true,
      startAddress: (json['startAddress'] as num?)?.toInt() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 10,
      scanRateMs: (json['scanRateMs'] as num?)?.toInt() ?? 1000,
      timeoutMs: (json['timeoutMs'] as num?)?.toInt() ?? 1000,
      retryCount: (json['retryCount'] as num?)?.toInt() ?? 1,
      autoChunk: (json['autoChunk'] as bool?) ?? true,
      defaultDataType:
          _enumByName(RegisterDataType.values, json['defaultDataType']) ?? RegisterDataType.uint16,
      endianOrder: _enumByName(EndianOrder.values, json['endianOrder']) ?? EndianOrder.abcd,
      asciiEnabled: (json['asciiEnabled'] as bool?) ?? false,
      asciiDisplayMode:
          _enumByName(AsciiDisplayMode.values, json['asciiDisplayMode']) ??
              AsciiDisplayMode.oneCharPerReg,
      rowMetadata: meta,
    );
  }
}

class AppState {
  const AppState({
    this.profile = const ConnectionProfile(),
    this.tabs = const [],
    this.activeTabIndex = 0,
    this.connected = false,
    this.connecting = false,
    this.polling = false,
    this.paused = false,
    this.txCount = 0,
    this.rxCount = 0,
    this.errCount = 0,
    this.txBytes = 0,
    this.rxBytes = 0,
    this.txKbps = 0.0,
    this.rxKbps = 0.0,
    this.lastExceptionLabel,
    this.statusMessage = 'Siap — pilih koneksi atau USB adapter',
    this.trafficLogs = const [],
    this.trafficPaused = false,
    this.usbDevices = const [],
    this.darkMode = false,
    this.keepScreenOn = true,
    this.csvRecording = false,
    this.csvRowCount = 0,
    this.visibleColumns = const VisibleColumns(),
  });

  final ConnectionProfile profile;
  final List<PollTabState> tabs;
  final int activeTabIndex;
  final bool connected;
  final bool connecting;
  final bool polling;
  final bool paused;
  final int txCount;
  final int rxCount;
  final int errCount;
  final int txBytes;
  final int rxBytes;
  final double txKbps;
  final double rxKbps;
  final String? lastExceptionLabel;
  final String statusMessage;
  final List<TrafficLogEntry> trafficLogs;
  final bool trafficPaused;
  final List<UsbDeviceInfo> usbDevices;
  final bool darkMode;
  final bool keepScreenOn;
  final bool csvRecording;
  final int csvRowCount;
  final VisibleColumns visibleColumns;

  PollTabState? get activeTab =>
      tabs.isEmpty ? null : tabs[activeTabIndex.clamp(0, tabs.length - 1)];

  AppState copyWith({
    ConnectionProfile? profile,
    List<PollTabState>? tabs,
    int? activeTabIndex,
    bool? connected,
    bool? connecting,
    bool? polling,
    bool? paused,
    int? txCount,
    int? rxCount,
    int? errCount,
    int? txBytes,
    int? rxBytes,
    double? txKbps,
    double? rxKbps,
    String? lastExceptionLabel,
    bool clearException = false,
    String? statusMessage,
    List<TrafficLogEntry>? trafficLogs,
    bool? trafficPaused,
    List<UsbDeviceInfo>? usbDevices,
    bool? darkMode,
    bool? keepScreenOn,
    bool? csvRecording,
    int? csvRowCount,
    VisibleColumns? visibleColumns,
  }) =>
      AppState(
        profile: profile ?? this.profile,
        tabs: tabs ?? this.tabs,
        activeTabIndex: activeTabIndex ?? this.activeTabIndex,
        connected: connected ?? this.connected,
        connecting: connecting ?? this.connecting,
        polling: polling ?? this.polling,
        paused: paused ?? this.paused,
        txCount: txCount ?? this.txCount,
        rxCount: rxCount ?? this.rxCount,
        errCount: errCount ?? this.errCount,
        txBytes: txBytes ?? this.txBytes,
        rxBytes: rxBytes ?? this.rxBytes,
        txKbps: txKbps ?? this.txKbps,
        rxKbps: rxKbps ?? this.rxKbps,
        lastExceptionLabel:
            clearException ? null : (lastExceptionLabel ?? this.lastExceptionLabel),
        statusMessage: statusMessage ?? this.statusMessage,
        trafficLogs: trafficLogs ?? this.trafficLogs,
        trafficPaused: trafficPaused ?? this.trafficPaused,
        usbDevices: usbDevices ?? this.usbDevices,
        darkMode: darkMode ?? this.darkMode,
        keepScreenOn: keepScreenOn ?? this.keepScreenOn,
        csvRecording: csvRecording ?? this.csvRecording,
        csvRowCount: csvRowCount ?? this.csvRowCount,
        visibleColumns: visibleColumns ?? this.visibleColumns,
      );
}

T? _enumByName<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}
