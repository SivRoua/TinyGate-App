import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/provisioning_code.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_sheet.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/lan_gateway_section.dart';
import '../widgets/pill_badge.dart';
import '../widgets/provisioning_guide.dart';
import '../widgets/radar_illustration.dart';
import 'scanner_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _scanCode(BuildContext context) async {
    final code = await Navigator.of(context).push<ProvisioningCode>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const ScannerScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (code != null && context.mounted) {
      await _openSetup(context, code);
    }
  }

  Future<void> _openSetup(BuildContext context, ProvisioningCode code) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SetupScreen(code: code)),
    );
  }

  Future<void> _manualEntry(BuildContext context) async {
    final code = await showAppSheet<ProvisioningCode>(
      context: context,
      title: '手动输入配网码',
      subtitle: '输入网关屏幕二维码所对应的文本内容',
      builder: (_) => const _ManualCodeForm(),
    );
    if (code != null && context.mounted) {
      await _openSetup(context, code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AuroraBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontal = constraints.maxWidth >= 640 ? 32.0 : 20.0;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _BrandBar(
                          onHelp: () => showProvisioningGuide(context),
                        ),
                        const SizedBox(height: 22),
                        GlassCard(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                          glowColor: AppColors.accent,
                          child: Column(
                            children: [
                              const RadarIllustration(size: 190),
                              const PillBadge(
                                label: 'BLE 本地配网',
                                icon: Icons.bluetooth_rounded,
                                tone: PillTone.info,
                              ),
                              const SizedBox(height: 14),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(text: '扫一扫，'),
                                    TextSpan(
                                      text: '三步',
                                      style: TextStyle(
                                        color: AppColors.accentBright,
                                      ),
                                    ),
                                    const TextSpan(text: '\n让网关联网'),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                                style: AppTypography.display,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                '扫描网关 OLED 上的二维码，通过蓝牙写入 Wi-Fi 凭据，再接入 BLE 传感器与控制器。',
                                textAlign: TextAlign.center,
                                style: AppTypography.body,
                              ),
                              const SizedBox(height: 22),
                              PrimaryButton(
                                label: '扫描网关二维码',
                                icon: Icons.qr_code_scanner_rounded,
                                onPressed: () => _scanCode(context),
                              ),
                              const SizedBox(height: 12),
                              SecondaryButton(
                                label: '手动输入配网码',
                                icon: Icons.keyboard_alt_outlined,
                                onPressed: () => _manualEntry(context),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        const LanGatewaySection(),
                        const SizedBox(height: 26),
                        const Text('配网前请确认', style: AppTypography.title),
                        const SizedBox(height: 12),
                        const _PrepItem(
                          icon: Icons.qr_code_2_rounded,
                          tint: AppColors.accentBright,
                          title: '网关屏幕显示二维码',
                          subtitle: '无 Wi-Fi 且未接入 BLE 终端时，OLED 会自动显示配网码。',
                        ),
                        const SizedBox(height: 10),
                        const _PrepItem(
                          icon: Icons.bluetooth_rounded,
                          tint: AppColors.cyan,
                          title: '手机蓝牙已开启',
                          subtitle: '配网全程通过 BLE 本地通道完成，请保持网关在 1 米范围内。',
                        ),
                        const SizedBox(height: 10),
                        const _PrepItem(
                          icon: Icons.wifi_rounded,
                          tint: AppColors.violet,
                          title: '使用 2.4 GHz Wi-Fi',
                          subtitle: 'ESP32-C6 仅支持 2.4 GHz 频段；密码为 8–63 位，开放网络可留空。',
                        ),
                        const SizedBox(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 15,
                              color: AppColors.muted,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                'Wi-Fi 凭据仅经 BLE 写入本地网关，不会上传服务器',
                                textAlign: TextAlign.center,
                                style: AppTypography.caption,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BrandBar extends StatelessWidget {
  const _BrandBar({required this.onHelp});

  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF5EEAD4),
                AppColors.accentBright,
                AppColors.accent,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.accent.withValues(alpha: 0.30),
                blurRadius: 20,
                spreadRadius: -2,
              ),
            ],
          ),
          child: const Icon(
            Icons.hub_rounded,
            color: AppColors.onAccent,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TinyGate',
                style: TextStyle(
                  fontFamily: AppTypography.sans,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: AppColors.text,
                ),
              ),
              Text('网关配网助手', style: AppTypography.caption),
            ],
          ),
        ),
        GlassIconButton(
          icon: Icons.help_outline_rounded,
          tooltip: '配网指引',
          onPressed: onHelp,
        ),
      ],
    );
  }
}

class _PrepItem extends StatelessWidget {
  const _PrepItem({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: tint.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, color: tint, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.title),
                const SizedBox(height: 3),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ManualCodeForm extends StatefulWidget {
  const _ManualCodeForm();

  @override
  State<_ManualCodeForm> createState() => _ManualCodeFormState();
}

class _ManualCodeFormState extends State<_ManualCodeForm> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted || text == null) return;
    _controller.text = text.trim();
    _formKey.currentState?.validate();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final code = ProvisioningCode.tryParse(_controller.text);
    if (code == null) return;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _controller,
            autofocus: true,
            minLines: 1,
            maxLines: 2,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            style: AppTypography.monoText(
              fontSize: 13,
              color: AppColors.text,
            ),
            decoration: InputDecoration(
              labelText: '配网码',
              hintText: 'tg://prov?v=1&gw=tinygate-dev&t=fe0b-43',
              prefixIcon: const Icon(Icons.qr_code_2_rounded),
              suffixIcon: IconButton(
                tooltip: '粘贴剪贴板内容',
                icon: const Icon(Icons.content_paste_rounded),
                onPressed: _paste,
              ),
            ),
            validator: (value) {
              if (ProvisioningCode.tryParse(value ?? '') == null) {
                return '配网码格式不正确，应类似 tg://prov?v=1&gw=tinygate-dev&t=fe0b-43';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          const Text(
            '配网码只包含网关标识与本次启动的会话令牌，不包含 Wi-Fi 密码。',
            style: AppTypography.caption,
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: '继续配置',
            icon: Icons.arrow_forward_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
