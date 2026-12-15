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

enum TerminalReceiptResult { connecting, failed, invalid }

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
  const TerminalNotification({required this.result});

  final TerminalReceiptResult result;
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
        return switch (map['result']) {
          'connecting' => const TerminalNotification(
            result: TerminalReceiptResult.connecting,
          ),
          'failed' => const TerminalNotification(
            result: TerminalReceiptResult.failed,
          ),
          'invalid' => const TerminalNotification(
            result: TerminalReceiptResult.invalid,
          ),
          _ => null,
        };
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
