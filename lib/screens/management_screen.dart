import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/lan_gateway.dart';
import '../models/management_snapshot.dart';
import '../services/management_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/pill_badge.dart';

/// LAN management page reached from the home-screen mDNS gateway list.
class ManagementScreen extends StatefulWidget {
  const ManagementScreen({
    super.key,
    required this.gateway,
    this.api = const ManagementApi(),
  });

  final LanGateway gateway;
  final ManagementApi api;

  @override
  State<ManagementScreen> createState() => _ManagementScreenState();
}

class _ManagementScreenState extends State<ManagementScreen> {
  GatewayManagementSnapshot? _snapshot;
  String? _error;
  bool _loading = true;
  bool _refreshing = false;
  bool _sendingCommand = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      unawaited(_load(silent: true));
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_refreshing) return;
    _refreshing = true;
    if (!silent && mounted) {
      setState(() {
        _loading = _snapshot == null;
        _error = null;
      });
    }
    try {
      final snapshot = await widget.api.fetchSnapshot(widget.gateway.baseUrl);
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _error = null;
        _loading = false;
      });
    } on ManagementApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _sendPower({
    required ManagedDevice device,
    required ManagedEndpoint endpoint,
    required bool power,
  }) async {
    if (_sendingCommand) return;
    final parsedEndpoint = int.tryParse(endpoint.endpoint);
    if (parsedEndpoint == null) return;
    setState(() => _sendingCommand = true);
    try {
      await widget.api.sendSetPower(
        baseUrl: widget.gateway.baseUrl,
        deviceId: device.deviceId,
        endpoint: parsedEndpoint,
        power: power,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(power ? '已下发开启指令，等待设备回报状态…' : '已下发关闭指令，等待设备回报状态…'),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await _load(silent: true);
    } on ManagementApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _sendingCommand = false);
    }
  }

  Future<bool> _sendBrightness({
    required ManagedDevice device,
    required ManagedEndpoint endpoint,
    required int brightness,
  }) async {
    if (_sendingCommand || !device.online) return false;
    final parsedEndpoint = int.tryParse(endpoint.endpoint);
    if (parsedEndpoint == null) return false;
    setState(() => _sendingCommand = true);
    try {
      await widget.api.sendSetBrightness(
        baseUrl: widget.gateway.baseUrl,
        deviceId: device.deviceId,
        endpoint: parsedEndpoint,
        brightness: brightness,
      );
      if (!mounted) return false;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('亮度指令已下发')));
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await _load(silent: true);
      return true;
    } on ManagementApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return false;
    } finally {
      if (mounted) setState(() => _sendingCommand = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    GlassIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: '返回首页',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '管理网关',
                            style: TextStyle(
                              fontFamily: AppTypography.sans,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: AppColors.text,
                            ),
                          ),
                          Text(
                            '${widget.gateway.ip}:${widget.gateway.port}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.monoText(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GlassIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: '立即刷新',
                      onPressed: () => unawaited(_load()),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _snapshot == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                valueColor: AlwaysStoppedAnimation(AppColors.accentBright),
              ),
            ),
            SizedBox(height: 14),
            Text('正在连接局域网网关…', style: AppTypography.body),
          ],
        ),
      );
    }

    final snapshot = _snapshot;
    if (snapshot == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
              child: Column(
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.30),
                      ),
                    ),
                    child: const Icon(
                      Icons.wifi_off_rounded,
                      color: AppColors.warning,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '无法连接网关',
                    style: AppTypography.title.copyWith(fontSize: 17),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _error ?? '请确认手机与网关仍在同一个 Wi-Fi 下。',
                    textAlign: TextAlign.center,
                    style: AppTypography.body,
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: '重新连接',
                    icon: Icons.refresh_rounded,
                    onPressed: () => unawaited(_load()),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final info = snapshot.info;
    final devices = snapshot.devices;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GatewayCard(info: info, gateway: widget.gateway),
              if (_error != null) ...[
                const SizedBox(height: 12),
                _InlineNotice(
                  message: '刷新失败，显示上次数据：$_error',
                  tone: AppColors.warning,
                  icon: Icons.cloud_off_rounded,
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: Text('已接入设备', style: AppTypography.title),
                  ),
                  PillBadge(
                    label: '${devices.length} 个',
                    tone: PillTone.violet,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (devices.isEmpty)
                const _NoDevicesCard()
              else
                for (var index = 0; index < devices.length; index++) ...[
                  _DeviceCard(
                    device: devices[index],
                    busy: _sendingCommand,
                    onSetBrightness: (endpoint, value) => _sendBrightness(
                      device: devices[index],
                      endpoint: endpoint,
                      brightness: value,
                    ),
                    onTogglePower: (endpoint, value) => unawaited(
                      _sendPower(
                        device: devices[index],
                        endpoint: endpoint,
                        power: value,
                      ),
                    ),
                  ),
                  if (index != devices.length - 1) const SizedBox(height: 12),
                ],
              const SizedBox(height: 20),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sync_rounded, size: 14, color: AppColors.muted),
                  SizedBox(width: 6),
                  Text('每 3 秒自动刷新 · 局域网直连', style: AppTypography.caption),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GatewayCard extends StatelessWidget {
  const _GatewayCard({required this.info, required this.gateway});

  final GatewayInfo info;
  final LanGateway gateway;

  @override
  Widget build(BuildContext context) {
    final online = info.wifiConnected;
    return GlassCard(
      padding: const EdgeInsets.all(18),
      glowColor: online ? AppColors.accent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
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
                      color: AppColors.accent.withValues(alpha: 0.28),
                      blurRadius: 20,
                      spreadRadius: -3,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.hub_rounded,
                  color: AppColors.onAccent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'TINYGATE 网关',
                            style: AppTypography.caption,
                          ),
                        ),
                        PillBadge(
                          label: online ? '在线' : '离线',
                          showDot: true,
                          tone: online ? PillTone.success : PillTone.warning,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      info.gatewayId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.heading.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${info.instanceName} · ${info.hostname}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.monoText(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SoftPanel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                _InfoRow(label: 'IP 地址', value: info.ip ?? gateway.ip),
                const Divider(height: 1),
                _InfoRow(label: '服务端口', value: '${info.port}'),
                const Divider(height: 1),
                _InfoRow(label: '固件版本', value: 'v${info.firmware}'),
                const Divider(height: 1),
                _InfoRow(
                  label: 'Zigbee 协调器',
                  value: info.zigbeeReady ? '已就绪' : '未就绪',
                  valueColor: info.zigbeeReady
                      ? AppColors.accentBright
                      : AppColors.warning,
                ),
                const Divider(height: 1),
                _InfoRow(label: '启动计数', value: '${info.bootCounter}'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.valueColor = AppColors.text,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTypography.caption)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.monoText(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoDevicesCard extends StatelessWidget {
  const _NoDevicesCard();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.violet.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.sensors_off_rounded,
              color: AppColors.violet,
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text('网关还没有发现设备', style: AppTypography.title.copyWith(fontSize: 15)),
          const SizedBox(height: 4),
          const Text(
            '让 Zigbee 传感器入网或通过 BLE 连接控制器后，这里会自动显示它的属性。',
            textAlign: TextAlign.center,
            style: AppTypography.caption,
          ),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.busy,
    required this.onSetBrightness,
    required this.onTogglePower,
  });

  final ManagedDevice device;
  final bool busy;
  final Future<bool> Function(ManagedEndpoint endpoint, int value)
  onSetBrightness;
  final void Function(ManagedEndpoint endpoint, bool value) onTogglePower;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
                child: Icon(
                  device.isBle
                      ? Icons.bluetooth_rounded
                      : Icons.sensors_rounded,
                  color: AppColors.cyan,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.protocolLabel,
                      style: AppTypography.title.copyWith(fontSize: 14.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      device.deviceId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.monoText(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PillBadge(
                label: device.online ? '在线' : '离线',
                showDot: true,
                tone: device.online ? PillTone.success : PillTone.warning,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (device.endpoints.isEmpty)
            const Text('暂无属性上报', style: AppTypography.caption)
          else
            for (final endpoint in device.endpoints) ...[
              if (device.endpoints.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6, left: 2),
                  child: Text(
                    '端点 ${endpoint.endpoint}',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              for (
                var index = 0;
                index < endpoint.properties.length;
                index++
              ) ...[
                _PropertyRow(
                  property: endpoint.properties[index],
                  endpoint: endpoint,
                  busy: busy,
                  deviceIsBle: device.isBle,
                  online: device.online,
                  onSetBrightness: onSetBrightness,
                  onTogglePower: onTogglePower,
                ),
                if (index != endpoint.properties.length - 1)
                  const SizedBox(height: 8),
              ],
              if (endpoint != device.endpoints.last) const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _PropertyRow extends StatelessWidget {
  const _PropertyRow({
    required this.property,
    required this.endpoint,
    required this.busy,
    required this.deviceIsBle,
    required this.online,
    required this.onSetBrightness,
    required this.onTogglePower,
  });

  final ManagedProperty property;
  final ManagedEndpoint endpoint;
  final bool busy;
  final bool deviceIsBle;
  final bool online;
  final Future<bool> Function(ManagedEndpoint endpoint, int value)
  onSetBrightness;
  final void Function(ManagedEndpoint endpoint, bool value) onTogglePower;

  IconData _iconFor(String name) {
    return switch (name) {
      'temperature' => Icons.thermostat_rounded,
      'humidity' => Icons.water_drop_rounded,
      'illuminance' => Icons.light_mode_rounded,
      'brightness' => Icons.brightness_6_rounded,
      'power' => Icons.power_settings_new_rounded,
      _ => Icons.sensors_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final unit = property.displayUnit.trim().isNotEmpty
        ? property.displayUnit.trim()
        : property.unit;
    if (deviceIsBle &&
        property.name == 'brightness' &&
        property.brightnessValue != null) {
      return SoftPanel(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: _LanBrightnessControl(
          label: property.label,
          propertyName: property.name,
          unit: unit,
          value: property.brightnessValue!,
          busy: busy,
          online: online,
          onChanged: (value) => onSetBrightness(endpoint, value),
        ),
      );
    }
    return SoftPanel(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              _iconFor(property.name),
              size: 18,
              color: AppColors.accentBright,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  property.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  '${property.name} · ${property.unit.isEmpty ? '无单位' : property.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (property.name == 'power' && property.value is bool) ...[
            Text(
              property.formattedValue,
              style: AppTypography.label.copyWith(
                color: property.value == true
                    ? AppColors.accentBright
                    : AppColors.muted,
              ),
            ),
            const SizedBox(width: 6),
            Switch(
              value: property.value == true,
              activeThumbColor: AppColors.onAccent,
              activeTrackColor: AppColors.accent,
              onChanged: busy
                  ? null
                  : (value) => onTogglePower(endpoint, value),
            ),
          ] else
            Text(
              unit.isEmpty
                  ? property.formattedValue
                  : '${property.formattedValue} $unit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.monoText(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
        ],
      ),
    );
  }
}

class _LanBrightnessControl extends StatefulWidget {
  const _LanBrightnessControl({
    required this.label,
    required this.propertyName,
    required this.unit,
    required this.value,
    required this.busy,
    required this.online,
    required this.onChanged,
  });

  final String label;
  final String propertyName;
  final String unit;
  final int value;
  final bool busy;
  final bool online;
  final Future<bool> Function(int value) onChanged;

  @override
  State<_LanBrightnessControl> createState() => _LanBrightnessControlState();
}

class _LanBrightnessControlState extends State<_LanBrightnessControl> {
  double? _dragValue;
  bool _dragging = false;

  @override
  void didUpdateWidget(covariant _LanBrightnessControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging &&
        (oldWidget.value != widget.value ||
            (oldWidget.busy && !widget.busy) ||
            !widget.online)) {
      _dragValue = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayValue = (_dragValue ?? widget.value.toDouble()).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.brightness_6_rounded,
              size: 16,
              color: AppColors.accentBright,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.label, style: AppTypography.label),
                  Text(
                    '${widget.propertyName} · ${widget.unit.isEmpty ? '%' : widget.unit}',
                    style: AppTypography.caption.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Text(
              '$displayValue%',
              style: AppTypography.monoText(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.accentBright,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.accentBright,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
            thumbColor: AppColors.accentBright,
            overlayColor: AppColors.accent.withValues(alpha: 0.16),
            trackHeight: 3,
          ),
          child: Slider(
            value: (_dragValue ?? widget.value.toDouble()).clamp(0, 100),
            min: 0,
            max: 100,
            divisions: 100,
            onChangeStart: widget.busy || !widget.online
                ? null
                : (_) => _dragging = true,
            onChanged: widget.busy || !widget.online
                ? null
                : (next) => setState(() {
                    _dragging = true;
                    _dragValue = next;
                  }),
            onChangeEnd: widget.busy || !widget.online
                ? null
                : (next) async {
                    _dragging = false;
                    final ok = await widget.onChanged(next.round());
                    if (mounted && !ok) setState(() => _dragValue = null);
                  },
          ),
        ),
        if (!widget.online) Text('设备离线，暂不可调光', style: AppTypography.caption),
      ],
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({
    required this.message,
    required this.tone,
    required this.icon,
  });

  final String message;
  final Color tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: tone.withValues(alpha: 0.26)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: tone),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: AppTypography.caption)),
        ],
      ),
    );
  }
}
