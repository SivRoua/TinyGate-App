import 'dart:convert';

import 'terminal_binding.dart';

/// Wire contract for TinyGate BLE provisioning v1.
abstract final class ProvisioningUuids {
  static const String service = '6f1a0001-7d3c-4c1e-9a7f-74696e796761';
  static const String wifiWrite = '6f1a0002-7d3c-4c1e-9a7f-74696e796761';
  static const String statusNotify = '6f1a0003-7d3c-4c1e-9a7f-74696e796761';
  static const String terminalWrite = '6f1a0004-7d3c-4c1e-9a7f-74696e796761';

  static const int maxPayloadBytes = 128;
  static const int requestedMtu = 185;
}

class CredentialValidation {
  const CredentialValidation({this.ssidError, this.passwordError});

  final String? ssidError;
  final String? passwordError;

  bool get isValid => ssidError == null && passwordError == null;
}

abstract final class ProvisioningValidators {
  /// Mirrors the gateway contract: SSID 1..32 bytes, password 0 or 8..63 bytes,
  /// and the combined `ssid\npassword` payload at most 128 bytes.
  static CredentialValidation validateCredentials(
    String ssid,
    String password,
  ) {
    String? ssidError;
    String? passwordError;

    final ssidBytes = utf8.encode(ssid).length;
    final passwordBytes = utf8.encode(password).length;

    if (ssid.isEmpty) {
      ssidError = '请输入 Wi-Fi 名称';
    } else if (ssid.contains('\n') || ssid.contains('\r')) {
      ssidError = 'Wi-Fi 名称不能包含换行符';
    } else if (ssidBytes > 32) {
      ssidError = 'Wi-Fi 名称最多 32 字节（当前 $ssidBytes 字节）';
    }

    if (passwordBytes != 0 && (passwordBytes < 8 || passwordBytes > 63)) {
      passwordError = '密码需为 8–63 字节（当前 $passwordBytes 字节），或留空表示开放网络';
    }

    if (ssidError == null &&
        passwordError == null &&
        ssidBytes + 1 + passwordBytes > ProvisioningUuids.maxPayloadBytes) {
      passwordError = 'Wi-Fi 名称与密码合计不能超过 128 字节';
    }

    return CredentialValidation(
      ssidError: ssidError,
      passwordError: passwordError,
    );
  }

  static String normalizeAddress(String input) {
    final hex = input.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toUpperCase();
    if (hex.length != 12) return '';
    final groups = <String>[
      for (var index = 0; index < 12; index += 2)
        hex.substring(index, index + 2),
    ];
    return groups.join(':');
  }

  static String? validateTerminalAddress(String input) {
    final hex = input.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (hex.isEmpty) return '请输入终端蓝牙地址';
    if (hex.length != 12) {
      return '地址需为 12 位十六进制，例如 AA:BB:CC:DD:EE:FF';
    }
    return null;
  }

  static String buildTerminalCommand({
    required TerminalRole role,
    required String address,
    required AddressType addressType,
  }) {
    final normalized = normalizeAddress(address);
    return '${role.command} $normalized ${addressType.command}';
  }
}

enum WifiStatusState { connecting, online, failed }

enum TerminalReceiptResult {
  connecting,
  connected,
  disconnected,
  failed,
  invalid,
}

enum ScanStatusState { started, complete, failed }

sealed class GatewayNotification {
  const GatewayNotification();
}

final class WifiNotification extends GatewayNotification {
  const WifiNotification({required this.state, this.ip, this.reason});

  final WifiStatusState state;
  final String? ip;
  final String? reason;
}

final class TerminalNotification extends GatewayNotification {
  const TerminalNotification({
    required this.result,
    this.address,
    this.connection,
    this.reason,
  });

  final TerminalReceiptResult result;
  final String? address;
  final int? connection;
  final int? reason;
}

final class ScanNotification extends GatewayNotification {
  const ScanNotification({required this.state, this.devices, this.reason});

  final ScanStatusState state;
  final int? devices;
  final String? reason;
}

final class ScannedDeviceNotification extends GatewayNotification {
  const ScannedDeviceNotification({required this.device});

  final ScannedTerminal device;
}

enum BrightnessResult { reported, applied, failed }

final class BrightnessNotification extends GatewayNotification {
  const BrightnessNotification({
    required this.result,
    required this.address,
    this.value,
    this.reason,
  });

  final BrightnessResult result;
  final String address;
  final int? value;
  final String? reason;
}

/// Parse one JSON notification from characteristic `...0003`.
GatewayNotification? parseGatewayNotification(String payload) {
  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map) return null;
    final map = Map<String, dynamic>.from(decoded);
    switch (map['state']) {
      case 'connecting':
        return const WifiNotification(state: WifiStatusState.connecting);
      case 'online':
        final ip = map['ip'];
        return WifiNotification(
          state: WifiStatusState.online,
          ip: ip is String && ip.isNotEmpty ? ip : null,
        );
      case 'failed':
        final reason = map['reason'];
        return WifiNotification(
          state: WifiStatusState.failed,
          reason: reason is String ? reason : null,
        );
      case 'terminal':
        final result = switch (map['result']) {
          'connecting' => TerminalReceiptResult.connecting,
          'connected' => TerminalReceiptResult.connected,
          'disconnected' => TerminalReceiptResult.disconnected,
          'failed' => TerminalReceiptResult.failed,
          'invalid' => TerminalReceiptResult.invalid,
          _ => null,
        };
        if (result == null) return null;
        final address = map['address'];
        final connection = map['connection'];
        final reason = map['reason'];
        return TerminalNotification(
          result: result,
          address: address is String && address.isNotEmpty ? address : null,
          connection: connection is num ? connection.toInt() : null,
          reason: reason is num ? reason.toInt() : null,
        );
      case 'scan':
        final result = map['result'];
        if (result == 'started') {
          return const ScanNotification(state: ScanStatusState.started);
        }
        if (result == 'complete') {
          final devices = map['devices'];
          return ScanNotification(
            state: ScanStatusState.complete,
            devices: devices is num ? devices.toInt() : null,
          );
        }
        if (result == 'failed') {
          final reason = map['reason'];
          return ScanNotification(
            state: ScanStatusState.failed,
            reason: reason is String ? reason : null,
          );
        }
        return null;
      case 'scan_device':
        final rawName = map['name'];
        final rawAddress = map['address'];
        final rawType = map['type'];
        final rawRole = map['role'];
        final role = rawRole is String ? TerminalRole.tryParse(rawRole) : null;
        final addressType = rawType is String
            ? AddressType.tryParse(rawType)
            : null;
        final rssi = map['rssi'];
        if (rawName is! String ||
            rawAddress is! String ||
            role == null ||
            addressType == null ||
            rssi is! num) {
          return null;
        }
        final address = ProvisioningValidators.normalizeAddress(rawAddress);
        if (address.isEmpty) return null;
        return ScannedDeviceNotification(
          device: ScannedTerminal(
            name: rawName.isEmpty ? role.label : rawName,
            address: address,
            addressType: addressType,
            role: role,
            rssi: rssi.toInt(),
          ),
        );
      case 'brightness':
        final result = switch (map['result']) {
          'reported' => BrightnessResult.reported,
          'applied' => BrightnessResult.applied,
          'failed' => BrightnessResult.failed,
          _ => null,
        };
        final rawAddress = map['address'];
        if (result == null || rawAddress is! String) return null;
        final address = ProvisioningValidators.normalizeAddress(rawAddress);
        if (address.isEmpty) return null;
        final rawValue = map['value'];
        final value = rawValue is num ? rawValue.toInt() : null;
        if (value != null && (value < 0 || value > 100)) return null;
        final rawReason = map['reason'];
        return BrightnessNotification(
          result: result,
          address: address,
          value: value,
          reason: rawReason is String ? rawReason : null,
        );
      default:
        return null;
    }
  } on FormatException {
    return null;
  }
}

String wifiFailureMessage(String? reason) {
  return switch (reason) {
    'ssid' => 'Wi-Fi 名称为空或格式不正确',
    'wifi_init' => '网关 Wi-Fi 初始化失败，请重试',
    'connect' => '无法连接该 Wi-Fi，请检查密码或路由器信号',
    _ => 'Wi-Fi 连接失败，请检查名称与密码后重试',
  };
}

String scanFailureMessage(String? reason) {
  return switch (reason) {
    'busy' => '网关正在连接其他设备，请稍后重试',
    'start' => '网关启动蓝牙扫描失败，请重试',
    'reset' => '网关蓝牙重启中，请稍后重试',
    _ => '网关扫描失败，请重试',
  };
}

String brightnessFailureMessage(String? reason) {
  return switch (reason) {
    'not_connected' => '终端未连接，请先重新连接设备',
    'unsupported' => '该终端不支持亮度控制',
    'discover' => '读取终端控制服务失败',
    'subscribe' => '订阅终端亮度回执失败',
    'read' => '读取当前亮度失败',
    'write' => '写入亮度失败',
    'confirm' => '已写入亮度，但未收到终端确认',
    _ => '亮度控制失败，请重试',
  };
}
