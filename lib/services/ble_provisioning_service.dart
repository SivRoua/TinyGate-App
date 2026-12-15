import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

import '../models/provisioning_code.dart';
import '../models/provisioning_protocol.dart';
import '../models/terminal_binding.dart';

enum BleLinkState {
  idle,
  scanning,
  connecting,
  discovering,
  ready,
  disconnected,
  bluetoothOff,
  permissionDenied,
  unsupported,
  notFound,
  error,
}

enum WifiPhase { idle, sending, connecting, online, failed }

/// Owns the BLE session for one scanned provisioning code.
///
/// The UI observes this object through [AnimatedBuilder]; all mutations happen
/// on the UI isolate. Writes follow `contracts/provisioning.md`:
/// Wi-Fi credentials go to `...0002`, terminal commands to `...0004`, and
/// JSON status notifications arrive from `...0003`.
class BleProvisioningService extends ChangeNotifier {
  BleProvisioningService({required this.code});

  final ProvisioningCode code;

  BleLinkState _linkState = BleLinkState.idle;
  String? _linkDetail;
  String? _deviceId;
  String? _deviceName;
  final List<String> _nearbyDevices = [];
  final Set<String> _seenDeviceIds = {};

  WifiPhase _wifiPhase = WifiPhase.idle;
  String? _ipAddress;
  String? _wifiFailureReason;
  String? _requestedSsid;
  bool _wifiTakingLong = false;

  final List<TerminalBinding> _terminals = [];
  String? _terminalBusyId;
  final List<ScannedTerminal> _scannedDevices = [];
  bool _scanning = false;
  bool _scanCompleted = false;
  String? _scanError;

  StreamSubscription<BleDevice>? _scanSub;
  StreamSubscription<BleConnectionChange>? _connectionSub;
  StreamSubscription<Uint8List>? _valueSub;
  Timer? _wifiTimeoutTimer;
  Timer? _scanTimeoutTimer;

  int _generation = 0;
  bool _disposed = false;
  bool _connecting = false;

  BleLinkState get linkState => _linkState;
  String? get linkDetail => _linkDetail;
  String? get deviceName => _deviceName;
  bool get isReady => _linkState == BleLinkState.ready;
  int get nearbyDeviceCount => _seenDeviceIds.length;
  List<String> get nearbyDeviceNames => List.unmodifiable(_nearbyDevices);

  WifiPhase get wifiPhase => _wifiPhase;
  String? get ipAddress => _ipAddress;
  String? get wifiFailureReason => _wifiFailureReason;
  String? get requestedSsid => _requestedSsid;
  bool get wifiTakingLong => _wifiTakingLong;
  bool get wifiOnline => _wifiPhase == WifiPhase.online;

  List<TerminalBinding> get terminals => List.unmodifiable(_terminals);
  bool get terminalBusy => _terminalBusyId != null;

  List<ScannedTerminal> get scannedDevices =>
      List.unmodifiable(_scannedDevices);
  bool get scanning => _scanning;
  bool get scanCompleted => _scanCompleted;
  String? get scanError => _scanError;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _setLink(BleLinkState state, {String? detail}) {
    _linkState = state;
    _linkDetail = detail;
    _notify();
  }

  /// Search for this gateway's advertiser, connect, and enable the status
  /// notification. Safe to call again after a failure or disconnect.
  Future<void> connect() async {
    if (_disposed || _connecting) return;
    _connecting = true;
    final generation = ++_generation;
    try {
      await _cancelSubscriptions();
      await _safeStopScan();
      _resetScanState();
      final previousDevice = _deviceId;
      if (previousDevice != null) {
        _deviceId = null;
        try {
          await UniversalBle.disconnect(previousDevice);
        } catch (_) {
          // The link may already be gone; a fresh connect will recreate it.
        }
      }
      if (_disposed || generation != _generation) return;

      _setLink(BleLinkState.scanning, detail: '正在寻找 ${code.expectedBleName}');

      if (!await _ensureBluetooth(generation)) return;
      if (_disposed || generation != _generation) return;

      _nearbyDevices.clear();
      _seenDeviceIds.clear();
      final found = Completer<BleDevice?>();
      _scanSub = UniversalBle.scanStream.listen((device) {
        if (_disposed || generation != _generation) return;
        final name = device.name ?? device.rawName;
        if (_seenDeviceIds.add(device.deviceId)) {
          if (_nearbyDevices.length < 8) {
            _nearbyDevices.add(
              (name == null || name.isEmpty) ? device.deviceId : name,
            );
          }
          _notify();
        }
        if (!code.matchesDevice(name: name, services: device.services)) {
          return;
        }
        if (!found.isCompleted) found.complete(device);
      });

      try {
        // Filter by name/service on the Dart side instead of asking Android
        // for a native ScanFilter: ESP32-C6 puts its name in the scan response
        // and its 128-bit service UUID in the advertisement, and some Android
        // stacks drop one of the two packets when a native filter is present.
        // skipDuplicates stays off so the controller reports every advertisement
        // instead of switching to CALLBACK_TYPE_FIRST_MATCH.
        await UniversalBle.startScan(
          platformConfig: PlatformConfig(
            android: AndroidOptions(
              legacy: true,
              requestLocationPermission: false,
              scanMode: AndroidScanMode.lowLatency,
            ),
          ),
          skipDuplicates: false,
        );
        final device = await found.future.timeout(
          const Duration(seconds: 12),
          onTimeout: () => null,
        );
        await _safeStopScan();
        await _scanSub?.cancel();
        _scanSub = null;
        if (_disposed || generation != _generation) return;
        if (device == null) {
          _setLink(
            BleLinkState.notFound,
            detail:
                '没有发现 ${code.expectedBleName}。请确认网关屏幕仍显示二维码、蓝牙已开启，并靠近网关后重试。',
          );
          return;
        }
        await _connectToDevice(device, generation);
      } catch (error) {
        await _safeStopScan();
        if (_disposed || generation != _generation) return;
        _setLink(BleLinkState.error, detail: '搜索网关失败：${_friendlyError(error)}');
      }
    } finally {
      if (generation == _generation) _connecting = false;
    }
  }

  Future<bool> _ensureBluetooth(int generation) async {
    try {
      await UniversalBle.requestPermissions(withAndroidFineLocation: false);
    } catch (_) {
      if (generation == _generation) {
        _setLink(
          BleLinkState.permissionDenied,
          detail: '需要蓝牙权限才能搜索并连接网关。请在系统设置中允许本应用使用蓝牙。',
        );
      }
      return false;
    }
    if (_disposed || generation != _generation) return false;
    try {
      final availability = await UniversalBle.getBluetoothAvailabilityState();
      if (_disposed || generation != _generation) return false;
      switch (availability) {
        case AvailabilityState.poweredOn:
          return true;
        case AvailabilityState.poweredOff:
          _setLink(BleLinkState.bluetoothOff, detail: '请开启手机蓝牙，然后重新搜索网关。');
          return false;
        case AvailabilityState.unauthorized:
          _setLink(
            BleLinkState.permissionDenied,
            detail: '蓝牙权限未授权。请在系统设置中允许本应用使用蓝牙。',
          );
          return false;
        case AvailabilityState.unsupported:
          _setLink(BleLinkState.unsupported, detail: '这台设备不支持低功耗蓝牙（BLE）。');
          return false;
        case AvailabilityState.unknown:
        case AvailabilityState.resetting:
          _setLink(BleLinkState.error, detail: '蓝牙正在准备中，请稍后重试。');
          return false;
      }
    } catch (error) {
      if (generation == _generation) {
        _setLink(
          BleLinkState.error,
          detail: '检查蓝牙状态失败：${_friendlyError(error)}',
        );
      }
      return false;
    }
  }

  Future<void> enableBluetoothAndRetry() async {
    if (_disposed) return;
    try {
      final enabled = await UniversalBle.enableBluetooth(
        timeout: const Duration(seconds: 10),
      );
      if (_disposed) return;
      if (!enabled) {
        _setLink(BleLinkState.bluetoothOff, detail: '请开启蓝牙后重试。');
        return;
      }
    } catch (_) {
      if (_disposed) return;
      _setLink(BleLinkState.bluetoothOff, detail: '请在系统设置中开启蓝牙，然后重新搜索网关。');
      return;
    }
    await connect();
  }

  Future<void> _connectToDevice(BleDevice device, int generation) async {
    _setLink(
      BleLinkState.connecting,
      detail: '正在连接 ${device.name ?? code.expectedBleName}',
    );
    try {
      await UniversalBle.connect(
        device.deviceId,
        timeout: const Duration(seconds: 12),
      );
      if (_disposed || generation != _generation) return;
      _deviceId = device.deviceId;
      _deviceName = device.name?.isNotEmpty == true
          ? device.name
          : code.expectedBleName;

      _setLink(BleLinkState.discovering, detail: '正在读取配网服务');
      try {
        await UniversalBle.requestMtu(
          device.deviceId,
          ProvisioningUuids.requestedMtu,
          timeout: const Duration(seconds: 5),
        );
      } catch (_) {
        // iOS negotiates MTU automatically; a failed request is not fatal.
      }
      if (_disposed || generation != _generation) return;

      final services = await UniversalBle.discoverServices(
        device.deviceId,
        timeout: const Duration(seconds: 12),
      );
      if (_disposed || generation != _generation) return;

      final service = _findService(services, ProvisioningUuids.service);
      if (service == null) {
        await _abortConnection(generation, '网关缺少配网服务。请确认已烧录带 BLE 配网的固件。');
        return;
      }

      final characteristics = {
        for (final characteristic in service.characteristics)
          characteristic.uuid.toLowerCase(): characteristic,
      };
      final hasWifi = characteristics.containsKey(ProvisioningUuids.wifiWrite);
      final hasStatus = characteristics.containsKey(
        ProvisioningUuids.statusNotify,
      );
      final hasTerminal = characteristics.containsKey(
        ProvisioningUuids.terminalWrite,
      );
      if (!hasWifi || !hasStatus || !hasTerminal) {
        await _abortConnection(generation, '配网服务特征不完整，请检查网关固件版本。');
        return;
      }

      _valueSub = UniversalBle.characteristicValueStream(
        device.deviceId,
        ProvisioningUuids.statusNotify,
        serviceId: ProvisioningUuids.service,
      ).listen(_handleStatusBytes);

      _connectionSub = UniversalBle.connectionChangeStream(device.deviceId)
          .listen((change) {
            if (_disposed || generation != _generation) return;
            if (!change.isConnected && _linkState == BleLinkState.ready) {
              _generation++;
              _deviceId = null;
              _cancelWifiTimeout();
              _cancelScanTimeout();
              _scanning = false;
              _setLink(
                BleLinkState.disconnected,
                detail: '与网关的连接已断开，请重新连接后继续。',
              );
            }
          });

      await UniversalBle.subscribeNotifications(
        device.deviceId,
        ProvisioningUuids.service,
        ProvisioningUuids.statusNotify,
        timeout: const Duration(seconds: 8),
      );
      if (_disposed || generation != _generation) return;
      _setLink(BleLinkState.ready);
    } catch (error) {
      if (_disposed || generation != _generation) return;
      await _abortConnection(
        generation,
        '连接 ${code.expectedBleName} 失败：${_friendlyError(error)}',
      );
    }
  }

  Future<void> _abortConnection(int generation, String detail) async {
    final deviceId = _deviceId;
    _deviceId = null;
    await _cancelSubscriptions();
    if (deviceId != null) {
      try {
        await UniversalBle.disconnect(deviceId);
      } catch (_) {}
    }
    if (_disposed || generation != _generation) return;
    _setLink(BleLinkState.error, detail: detail);
  }

  /// Send `SSID\npassword` to the Wi-Fi credential characteristic.
  Future<void> writeWifiCredentials({
    required String ssid,
    required String password,
  }) async {
    final deviceId = _deviceId;
    if (_disposed || deviceId == null || _linkState != BleLinkState.ready) {
      return;
    }
    final payload = utf8.encode('$ssid\n$password');
    if (payload.length > ProvisioningUuids.maxPayloadBytes) return;

    _cancelWifiTimeout();
    _requestedSsid = ssid;
    _wifiFailureReason = null;
    _ipAddress = null;
    _wifiTakingLong = false;
    _wifiPhase = WifiPhase.sending;
    _notify();
    _startWifiTimeout();

    try {
      await UniversalBle.write(
        deviceId,
        ProvisioningUuids.service,
        ProvisioningUuids.wifiWrite,
        Uint8List.fromList(payload),
        withoutResponse: false,
        timeout: const Duration(seconds: 8),
      );
      if (_disposed) return;
      if (_wifiPhase == WifiPhase.sending) {
        _wifiPhase = WifiPhase.connecting;
        _notify();
      }
    } catch (_) {
      if (_disposed) return;
      _cancelWifiTimeout();
      _wifiPhase = WifiPhase.failed;
      _wifiFailureReason = '凭据发送失败，请重新连接网关后再试。';
      _notify();
    }
  }

  /// Send `brightness <address> <0..100>` for a connected controller.
  Future<bool> setBrightness(String address, int value) async {
    final deviceId = _deviceId;
    if (_disposed ||
        deviceId == null ||
        _linkState != BleLinkState.ready ||
        value < 0 ||
        value > 100) {
      return false;
    }
    final normalized = ProvisioningValidators.normalizeAddress(address);
    if (normalized.isEmpty) return false;
    final index = _terminals.indexWhere(
      (terminal) =>
          terminal.address == normalized &&
          terminal.status == TerminalStatus.connected,
    );
    if (index == -1) return false;
    final terminalId = _terminals[index].id;
    final command = 'brightness $normalized $value';
    try {
      await UniversalBle.write(
        deviceId,
        ProvisioningUuids.service,
        ProvisioningUuids.terminalWrite,
        Uint8List.fromList(utf8.encode(command)),
        withoutResponse: false,
        timeout: const Duration(seconds: 8),
      );
      if (_disposed) return false;
      final currentIndex = _terminals.indexWhere(
        (terminal) => terminal.id == terminalId,
      );
      if (currentIndex != -1) {
        _terminals[currentIndex] = _terminals[currentIndex].withBrightness(
          value,
        );
        _notify();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Ask the gateway to scan for nearby compatible BLE terminals.
  Future<bool> startScan() async {
    final deviceId = _deviceId;
    if (_disposed ||
        deviceId == null ||
        _linkState != BleLinkState.ready ||
        _scanning) {
      return false;
    }
    _cancelScanTimeout();
    _scannedDevices.clear();
    _scanCompleted = false;
    _scanError = null;
    _scanning = true;
    _notify();
    _scanTimeoutTimer = Timer(const Duration(seconds: 8), () {
      if (_disposed || !_scanning) return;
      _scanning = false;
      _scanError = '网关扫描超时，请确认蓝牙连接后重试';
      _notify();
    });

    try {
      await UniversalBle.write(
        deviceId,
        ProvisioningUuids.service,
        ProvisioningUuids.terminalWrite,
        Uint8List.fromList(utf8.encode('scan')),
        withoutResponse: false,
        timeout: const Duration(seconds: 8),
      );
      return true;
    } catch (_) {
      _cancelScanTimeout();
      _scanning = false;
      _scanError = '扫描指令发送失败，请检查蓝牙连接后重试';
      _notify();
      return false;
    }
  }

  /// Tap-to-connect a device returned by the gateway scan.
  Future<TerminalBinding?> connectScannedDevice(ScannedTerminal device) {
    if (_scanning) return Future.value(null);
    return _addTerminal(
      role: device.role,
      address: device.address,
      addressType: device.addressType,
      deviceName: device.name,
    );
  }

  /// Send `<role> <address> <public|random>` to the terminal characteristic.
  Future<TerminalBinding?> addTerminal({
    required TerminalRole role,
    required String address,
    required AddressType addressType,
  }) {
    return _addTerminal(
      role: role,
      address: address,
      addressType: addressType,
      deviceName: null,
    );
  }

  Future<TerminalBinding?> _addTerminal({
    required TerminalRole role,
    required String address,
    required AddressType addressType,
    required String? deviceName,
  }) async {
    final deviceId = _deviceId;
    if (_disposed ||
        deviceId == null ||
        _linkState != BleLinkState.ready ||
        _terminalBusyId != null) {
      return null;
    }
    final normalized = ProvisioningValidators.normalizeAddress(address);
    if (normalized.isEmpty) return null;

    final binding = TerminalBinding(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      role: role,
      address: normalized,
      addressType: addressType,
      status: TerminalStatus.sending,
      deviceName: deviceName,
    );
    _terminals.insert(0, binding);
    _terminalBusyId = binding.id;
    _notify();

    try {
      await UniversalBle.write(
        deviceId,
        ProvisioningUuids.service,
        ProvisioningUuids.terminalWrite,
        Uint8List.fromList(utf8.encode(binding.command)),
        withoutResponse: false,
        timeout: const Duration(seconds: 8),
      );
      return binding;
    } catch (_) {
      _updateTerminal(binding.id, TerminalStatus.failed);
      _terminalBusyId = null;
      _notify();
      return null;
    }
  }

  void _handleStatusBytes(Uint8List bytes) {
    if (_disposed) return;
    final text = utf8.decode(bytes, allowMalformed: true).trim();
    final notification = parseGatewayNotification(text);
    switch (notification) {
      case WifiNotification():
        _applyWifiNotification(notification);
      case TerminalNotification():
        _applyTerminalReceipt(notification);
      case ScanNotification():
        _applyScanNotification(notification);
      case ScannedDeviceNotification():
        _applyScannedDevice(notification.device);
      case BrightnessNotification():
        _applyBrightness(notification);
      case null:
        break;
    }
  }

  void _applyBrightness(BrightnessNotification notification) {
    final normalized = ProvisioningValidators.normalizeAddress(
      notification.address,
    );
    if (normalized.isEmpty) return;
    var index = _terminals.indexWhere(
      (terminal) =>
          terminal.address == normalized &&
          terminal.status == TerminalStatus.connected,
    );
    if (index == -1) {
      index = _terminals.indexWhere(
        (terminal) => terminal.address == normalized,
      );
    }
    if (index == -1) return;
    final terminal = _terminals[index];
    if (notification.result == BrightnessResult.failed) {
      _terminals[index] = terminal.withBrightness(
        notification.value ?? terminal.brightness,
        error: brightnessFailureMessage(notification.reason),
      );
    } else if (notification.value != null) {
      _terminals[index] = terminal.withBrightness(notification.value);
    }
    _notify();
  }

  void _applyScanNotification(ScanNotification notification) {
    switch (notification.state) {
      case ScanStatusState.started:
        _scanError = null;
      case ScanStatusState.complete:
        _cancelScanTimeout();
        _scanning = false;
        _scanCompleted = true;
        _scanError = null;
      case ScanStatusState.failed:
        _cancelScanTimeout();
        _scanning = false;
        _scanCompleted = false;
        _scanError = scanFailureMessage(notification.reason);
    }
    _notify();
  }

  void _applyScannedDevice(ScannedTerminal device) {
    final index = _scannedDevices.indexWhere((item) => item.id == device.id);
    if (index == -1) {
      _scannedDevices.add(device);
    } else {
      _scannedDevices[index] = device;
    }
    _scannedDevices.sort((left, right) {
      final byRssi = right.rssi.compareTo(left.rssi);
      if (byRssi != 0) return byRssi;
      return left.name.compareTo(right.name);
    });
    _notify();
  }

  void _applyWifiNotification(WifiNotification notification) {
    switch (notification.state) {
      case WifiStatusState.connecting:
        _wifiPhase = WifiPhase.connecting;
        _wifiFailureReason = null;
      case WifiStatusState.online:
        _cancelWifiTimeout();
        _wifiPhase = WifiPhase.online;
        _ipAddress = notification.ip;
        _wifiFailureReason = null;
        _wifiTakingLong = false;
      case WifiStatusState.failed:
        _cancelWifiTimeout();
        _wifiPhase = WifiPhase.failed;
        _wifiFailureReason = wifiFailureMessage(notification.reason);
        _wifiTakingLong = false;
    }
    _notify();
  }

  void _applyTerminalReceipt(TerminalNotification receipt) {
    final status = switch (receipt.result) {
      TerminalReceiptResult.connecting => TerminalStatus.connecting,
      TerminalReceiptResult.connected => TerminalStatus.connected,
      TerminalReceiptResult.disconnected => TerminalStatus.disconnected,
      TerminalReceiptResult.failed => TerminalStatus.failed,
      TerminalReceiptResult.invalid => TerminalStatus.invalid,
    };
    final rawAddress = receipt.address;
    final address = rawAddress == null
        ? null
        : ProvisioningValidators.normalizeAddress(rawAddress);
    var index = -1;
    if (address != null && address.isNotEmpty) {
      if (_terminalBusyId != null) {
        index = _terminals.indexWhere(
          (terminal) =>
              terminal.id == _terminalBusyId && terminal.address == address,
        );
      }
      if (index == -1) {
        index = _terminals.indexWhere(
          (terminal) => terminal.address == address,
        );
      }
    }
    if (index == -1 && _terminalBusyId != null) {
      index = _terminals.indexWhere(
        (terminal) => terminal.id == _terminalBusyId,
      );
    }
    if (index == -1) {
      _notify();
      return;
    }
    final terminal = _terminals[index];
    _terminals[index] = terminal.copyWith(status: status);
    if (_terminalBusyId == terminal.id &&
        receipt.result != TerminalReceiptResult.connecting) {
      _terminalBusyId = null;
    }
    _notify();
  }

  void _cancelScanTimeout() {
    _scanTimeoutTimer?.cancel();
    _scanTimeoutTimer = null;
  }

  void _resetScanState() {
    _cancelScanTimeout();
    _scanning = false;
    _scanCompleted = false;
    _scanError = null;
    _scannedDevices.clear();
  }

  void _updateTerminal(String id, TerminalStatus status) {
    final index = _terminals.indexWhere((terminal) => terminal.id == id);
    if (index == -1) return;
    _terminals[index] = _terminals[index].copyWith(status: status);
  }

  void _startWifiTimeout() {
    _wifiTimeoutTimer = Timer(const Duration(seconds: 20), () {
      if (_disposed) return;
      if (_wifiPhase == WifiPhase.sending ||
          _wifiPhase == WifiPhase.connecting) {
        _wifiTakingLong = true;
        _notify();
      }
    });
  }

  void _cancelWifiTimeout() {
    _wifiTimeoutTimer?.cancel();
    _wifiTimeoutTimer = null;
  }

  BleService? _findService(List<BleService> services, String uuid) {
    for (final service in services) {
      if (service.uuid.toLowerCase() == uuid) return service;
    }
    return null;
  }

  Future<void> _cancelSubscriptions() async {
    await _valueSub?.cancel();
    _valueSub = null;
    await _connectionSub?.cancel();
    _connectionSub = null;
    await _scanSub?.cancel();
    _scanSub = null;
  }

  Future<void> _safeStopScan() async {
    try {
      await UniversalBle.stopScan();
    } catch (_) {
      // Scanning may already be stopped.
    }
  }

  String _friendlyError(Object error) {
    if (error is TimeoutException) return '操作超时';
    if (error is UniversalBleException) {
      return error.message.isEmpty ? error.code.name : error.message;
    }
    final text = error.toString();
    return text.length > 120 ? '${text.substring(0, 120)}…' : text;
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _cancelWifiTimeout();
    _cancelScanTimeout();
    unawaited(_cancelSubscriptions());
    unawaited(_safeStopScan());
    final deviceId = _deviceId;
    _deviceId = null;
    if (deviceId != null) {
      unawaited(UniversalBle.disconnect(deviceId).catchError((_) {}));
    }
    super.dispose();
  }
}
