import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/lan_gateway.dart';
import '../screens/management_screen.dart';
import '../services/lan_discovery_service.dart';
import '../theme/app_theme.dart';
import 'app_buttons.dart';
import 'glass_card.dart';
import 'pill_badge.dart';

/// Home-screen section that discovers already-provisioned gateways on the
/// current Wi-Fi via mDNS (`_tinygate._tcp`).
class LanGatewaySection extends StatefulWidget {
  const LanGatewaySection({super.key});

  @override
  State<LanGatewaySection> createState() => _LanGatewaySectionState();
}

class _LanGatewaySectionState extends State<LanGatewaySection> {
  late final LanDiscoveryService _discovery;

  @override
  void initState() {
    super.initState();
    _discovery = LanDiscoveryService();
    unawaited(_discovery.start());
  }

  @override
  void dispose() {
    _discovery.dispose();
    super.dispose();
  }

  Future<void> _openManagement(LanGateway gateway) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManagementScreen(gateway: gateway),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _discovery,
      builder: (context, _) {
        final gateways = _discovery.gateways;
        final error = _discovery.error;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('局域网网关', style: AppTypography.title),
                      SizedBox(height: 3),
                      Text(
                        '同一 Wi-Fi 下已配网的 TinyGate 会自动出现，点击即可管理',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                GlassIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: '重新搜索局域网网关',
                  size: 42,
                  onPressed: () => unawaited(_discovery.restart()),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (error != null)
              GlassCard(
                padding: const EdgeInsets.all(16),
                borderColor: AppColors.danger.withValues(alpha: 0.35),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      color: AppColors.danger,
                      size: 22,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '局域网发现不可用',
                            style: AppTypography.title.copyWith(fontSize: 14.5),
                          ),
                          const SizedBox(height: 3),
                          Text(error, style: AppTypography.caption),
                          const SizedBox(height: 10),
                          SecondaryButton(
                            label: '重试',
                            icon: Icons.refresh_rounded,
                            height: 42,
                            onPressed: () => unawaited(_discovery.restart()),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else if (gateways.isEmpty)
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: AppColors.cyan.withValues(alpha: 0.22),
                        ),
                      ),
                      child: const Icon(
                        Icons.lan_outlined,
                        color: AppColors.cyan,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '正在搜索局域网网关…',
                            style: AppTypography.title,
                          ),
                          SizedBox(height: 3),
                          Text(
                            '请确认手机与网关连接到同一个 Wi-Fi',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation(
                          AppColors.accentBright,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (var index = 0; index < gateways.length; index++) ...[
                _GatewayTile(
                  gateway: gateways[index],
                  onTap: () => _openManagement(gateways[index]),
                ),
                if (index != gateways.length - 1) const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

class _GatewayTile extends StatelessWidget {
  const _GatewayTile({required this.gateway, required this.onTap});

  final LanGateway gateway;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      glowColor: AppColors.accent,
      onTap: onTap,
      semanticLabel: '管理网关 ${gateway.gatewayId ?? gateway.name}',
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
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
                  color: AppColors.accent.withValues(alpha: 0.26),
                  blurRadius: 18,
                  spreadRadius: -3,
                ),
              ],
            ),
            child: const Icon(
              Icons.hub_rounded,
              color: AppColors.onAccent,
              size: 24,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        gateway.gatewayId ?? gateway.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(fontSize: 15.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (gateway.firmware != null)
                      PillBadge(
                        label: 'v${gateway.firmware}',
                        tone: PillTone.info,
                        compact: true,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${gateway.ip}:${gateway.port} · ${gateway.instanceName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.monoText(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.muted,
            size: 22,
          ),
        ],
      ),
    );
  }
}
