import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/provisioning_protocol.dart';
import '../models/terminal_binding.dart';
import '../theme/app_theme.dart';
import 'app_buttons.dart';
import 'glass_card.dart';

/// Bottom-sheet form that validates a BLE terminal binding and returns it to
/// the setup screen. The actual GATT write happens in [BleProvisioningService].
class TerminalAddSheet extends StatefulWidget {
  const TerminalAddSheet({super.key});

  @override
  State<TerminalAddSheet> createState() => _TerminalAddSheetState();
}

class _TerminalAddSheetState extends State<TerminalAddSheet> {
  final _formKey = GlobalKey<FormState>();
  final _addressController = TextEditingController();
  TerminalRole _role = TerminalRole.sensor;
  AddressType _addressType = AddressType.public;

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final normalized = ProvisioningValidators.normalizeAddress(
      _addressController.text,
    );
    if (normalized.isEmpty) return;
    Navigator.of(context).pop(
      TerminalDraft(
        role: _role,
        address: normalized,
        addressType: _addressType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final normalized = ProvisioningValidators.normalizeAddress(
      _addressController.text,
    );
    final previewAddress = normalized.isNotEmpty
        ? normalized
        : 'AA:BB:CC:DD:EE:FF';
    final previewCommand =
        '${_role.command} $previewAddress ${_addressType.command}';

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('终端类型', style: AppTypography.label),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final role in TerminalRole.values) ...[
                Expanded(
                  child: _ChoiceCard(
                    selected: _role == role,
                    icon: role == TerminalRole.sensor
                        ? Icons.sensors_rounded
                        : Icons.toggle_on_rounded,
                    title: role.label,
                    subtitle: role == TerminalRole.sensor ? '采集数据' : '执行动作',
                    onTap: () => setState(() => _role = role),
                  ),
                ),
                if (role != TerminalRole.values.last) const SizedBox(width: 10),
              ],
            ],
          ),
          const SizedBox(height: 18),
          const Text('蓝牙地址', style: AppTypography.label),
          const SizedBox(height: 8),
          TextFormField(
            controller: _addressController,
            keyboardType: TextInputType.visiblePassword,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onFieldSubmitted: (_) => _submit(),
            inputFormatters: [
              LengthLimitingTextInputFormatter(17),
              FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F:\- ]')),
            ],
            style: AppTypography.monoText(fontSize: 14, color: AppColors.text),
            decoration: const InputDecoration(
              hintText: 'AA:BB:CC:DD:EE:FF',
              prefixIcon: Icon(Icons.bluetooth_rounded),
              helperText: '支持 12 位十六进制，冒号与空格可省略',
            ),
            validator: (value) =>
                ProvisioningValidators.validateTerminalAddress(value ?? ''),
          ),
          const SizedBox(height: 16),
          const Text('地址类型', style: AppTypography.label),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final type in AddressType.values) ...[
                Expanded(
                  child: _OptionPill(
                    selected: _addressType == type,
                    label: type.label,
                    command: type.command,
                    onTap: () => setState(() => _addressType = type),
                  ),
                ),
                if (type != AddressType.values.last) const SizedBox(width: 10),
              ],
            ],
          ),
          const SizedBox(height: 18),
          SoftPanel(
            padding: const EdgeInsets.all(13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.terminal_rounded,
                    size: 17,
                    color: AppColors.accentBright,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('将发送的指令', style: AppTypography.caption),
                      const SizedBox(height: 3),
                      Text(
                        previewCommand,
                        style: AppTypography.monoText(
                          fontSize: 12,
                          color: AppColors.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '网关将以 BLE Central 角色连接该终端，请确保终端已上电并处于广播状态。',
            style: AppTypography.caption,
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: '下发接入指令',
            icon: Icons.send_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accentBright : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title，$subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          splashColor: AppColors.accent.withValues(alpha: 0.12),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.045),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? AppColors.accent.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.10),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: AppTypography.title.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionPill extends StatelessWidget {
  const _OptionPill({
    required this.selected,
    required this.label,
    required this.command,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final String command;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label（$command）',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          splashColor: AppColors.accent.withValues(alpha: 0.12),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: selected
                    ? AppColors.accent.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.10),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 17,
                  color: selected ? AppColors.accentBright : AppColors.muted,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.sans,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.text : AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
