enum TerminalRole {
  sensor('sensor', '传感器', '采集温湿度、光照等环境数据'),
  controller('controller', '控制器', '接收指令并执行开关等动作');

  const TerminalRole(this.command, this.label, this.description);

  final String command;
  final String label;
  final String description;

  static TerminalRole? tryParse(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    for (final role in TerminalRole.values) {
      if (role.command == normalized) return role;
    }
    return null;
  }
}

enum AddressType {
  public('public', '公共地址'),
  random('random', '随机地址');

  const AddressType(this.command, this.label);

  final String command;
  final String label;

  static AddressType? tryParse(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    for (final type in AddressType.values) {
      if (type.command == normalized) return type;
    }
    return null;
  }
}

enum TerminalStatus {
  sending,
  connecting,
  connected,
  disconnected,
  failed,
  invalid,
}

class TerminalBinding {
  const TerminalBinding({
    required this.id,
    required this.role,
    required this.address,
    required this.addressType,
    required this.status,
    this.deviceName,
    this.brightness,
    this.brightnessError,
  });

  final String id;
  final TerminalRole role;
  final String address;
  final AddressType addressType;
  final TerminalStatus status;
  final String? deviceName;
  final int? brightness;
  final String? brightnessError;

  String get displayName =>
      (deviceName == null || deviceName!.isEmpty) ? role.label : deviceName!;

  String get command => '${role.command} $address ${addressType.command}';

  TerminalBinding copyWith({TerminalStatus? status}) => TerminalBinding(
    id: id,
    role: role,
    address: address,
    addressType: addressType,
    status: status ?? this.status,
    deviceName: deviceName,
    brightness: brightness,
    brightnessError: brightnessError,
  );

  TerminalBinding withBrightness(int? value, {String? error}) =>
      TerminalBinding(
        id: id,
        role: role,
        address: address,
        addressType: addressType,
        status: status,
        deviceName: deviceName,
        brightness: value,
        brightnessError: error,
      );
}

/// One compatible BLE sensor/controller reported by the gateway's scan.
class ScannedTerminal {
  const ScannedTerminal({
    required this.name,
    required this.address,
    required this.addressType,
    required this.role,
    required this.rssi,
  });

  final String name;
  final String address;
  final AddressType addressType;
  final TerminalRole role;
  final int rssi;

  String get id => '${addressType.command}:$address';

  String get command => '${role.command} $address ${addressType.command}';
}

/// Validated input from the "add terminal" sheet.
class TerminalDraft {
  const TerminalDraft({
    required this.role,
    required this.address,
    required this.addressType,
  });

  final TerminalRole role;
  final String address;
  final AddressType addressType;
}
