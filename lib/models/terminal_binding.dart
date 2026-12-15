enum TerminalRole {
  sensor('sensor', '传感器', '采集温湿度、光照等环境数据'),
  controller('controller', '控制器', '接收指令并执行开关等动作');

  const TerminalRole(this.command, this.label, this.description);

  final String command;
  final String label;
  final String description;
}

enum AddressType {
  public('public', '公共地址'),
  random('random', '随机地址');

  const AddressType(this.command, this.label);

  final String command;
  final String label;
}

enum TerminalStatus { sending, connecting, failed, invalid }

class TerminalBinding {
  const TerminalBinding({
    required this.id,
    required this.role,
    required this.address,
    required this.addressType,
    required this.status,
  });

  final String id;
  final TerminalRole role;
  final String address;
  final AddressType addressType;
  final TerminalStatus status;

  String get command => '${role.command} $address ${addressType.command}';

  TerminalBinding copyWith({TerminalStatus? status}) => TerminalBinding(
    id: id,
    role: role,
    address: address,
    addressType: addressType,
    status: status ?? this.status,
  );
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
