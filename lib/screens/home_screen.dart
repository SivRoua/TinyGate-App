import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/lan_gateway.dart';
import '../models/management_snapshot.dart';
import '../models/provisioning_code.dart';
import '../services/lan_discovery_service.dart';
import '../services/management_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_sheet.dart';
import '../widgets/aurora_background.dart';
import '../widgets/device_control_card.dart';
import '../widgets/glass_card.dart';
import '../widgets/pill_badge.dart';
import '../widgets/provisioning_guide.dart';
import '../widgets/radar_illustration.dart';
import 'management_screen.dart';
import 'scanner_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.api = const ManagementApi(),
    this.initialGateways = const [],
    this.disableDiscovery = false,
  });

  final ManagementApi api;
  final List<LanGateway> initialGateways;
  final bool disableDiscovery;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final LanDiscoveryService _discovery;
  late final List<LanGateway> _manualGateways;
  final Map<String, GatewayManagementSnapshot> _snapshots = {};
  final Set<String> _loading = {};
  final Map<String, String> _errors = {};
  final Set<String> _sending = {};
  Timer? _pollTimer;

  List<LanGateway> get _gateways {
    final all = <String, LanGateway>{};
    for (final gateway in [..._discovery.gateways, ..._manualGateways]) {
      all[gateway.id] = gateway;
    }
    return all.values.toList();
  }

  @override
  void initState() {
    super.initState();
    _discovery = LanDiscoveryService();
    _manualGateways = [...widget.initialGateways];
    _discovery.addListener(_onGatewaysChanged);
    if (!widget.disableDiscovery) unawaited(_discovery.start());
    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _pollAll(silent: true),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _pollAll());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _discovery.removeListener(_onGatewaysChanged);
    _discovery.dispose();
    super.dispose();
  }

  void _onGatewaysChanged() {
    if (mounted) setState(() {});
    _pollAll(silent: true);
  }

  Future<void> _pollAll({bool silent = false}) async {
    for (final gateway in _gateways) {
      if (_loading.contains(gateway.id)) continue;
      _loading.add(gateway.id);
      try {
        final snapshot = await widget.api.fetchSnapshot(gateway.baseUrl);
        if (!mounted) return;
        setState(() {
          _snapshots[gateway.id] = snapshot;
          _errors.remove(gateway.id);
        });
      } on ManagementApiException catch (error) {
        if (mounted) setState(() => _errors[gateway.id] = error.message);
      } finally {
        _loading.remove(gateway.id);
      }
    }
    if (mounted && !silent) setState(() {});
  }

  Future<void> _scanCode() async {
    final code = await Navigator.of(context).push<ProvisioningCode>(
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
    if (code != null && mounted) await _openSetup(code);
  }

  Future<void> _openSetup(ProvisioningCode code) async {
    final gateway = await Navigator.of(context).push<LanGateway>(
      MaterialPageRoute(builder: (_) => SetupScreen(code: code)),
    );
    if (gateway != null && mounted) _addGateway(gateway);
  }

  void _addGateway(LanGateway gateway) {
    setState(() {
      _manualGateways.removeWhere(
        (item) => item.ip == gateway.ip && item.port == gateway.port,
      );
      _manualGateways.add(gateway);
    });
    unawaited(_pollAll());
  }

  Future<void> _manualEntry() async {
    final code = await showAppSheet<ProvisioningCode>(
      context: context,
      title: '手动输入配网码',
      subtitle: '输入网关屏幕二维码所对应的文本内容',
      builder: (_) => const _ManualCodeForm(),
    );
    if (code != null && mounted) await _openSetup(code);
  }

  Future<void> _addByIp() async {
    final gateway = await showAppSheet<LanGateway>(
      context: context,
      title: '输入网关 IP 直连',
      subtitle: '连接同一局域网内已联网的 TinyGate',
      builder: (_) => const _GatewayIpForm(),
    );
    if (gateway != null && mounted) _addGateway(gateway);
  }

  Future<void> _showAddSheet() async {
    await showAppSheet<void>(
      context: context,
      title: '添加网关或配网',
      subtitle: '选择发现网关或开始首次配网的方式',
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ActionTile(
            icon: Icons.qr_code_scanner_rounded,
            title: '扫描二维码配网',
            onTap: () {
              Navigator.pop(sheetContext);
              unawaited(_scanCode());
            },
          ),
          _ActionTile(
            icon: Icons.keyboard_rounded,
            title: '手动输入配网码',
            onTap: () {
              Navigator.pop(sheetContext);
              unawaited(_manualEntry());
            },
          ),
          _ActionTile(
            icon: Icons.lan_rounded,
            title: '输入网关 IP 直连',
            onTap: () {
              Navigator.pop(sheetContext);
              unawaited(_addByIp());
            },
          ),
          _ActionTile(
            icon: Icons.menu_book_rounded,
            title: '查看配网指引',
            onTap: () {
              Navigator.pop(sheetContext);
              showProvisioningGuide(context);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _sendPower(
    LanGateway gateway,
    ManagedDevice device,
    ManagedEndpoint endpoint,
    bool power,
  ) async {
    final ep = int.tryParse(endpoint.endpoint);
    if (ep == null || _sending.contains(gateway.id)) return;
    setState(() => _sending.add(gateway.id));
    try {
      await widget.api.sendSetPower(
        baseUrl: gateway.baseUrl,
        deviceId: device.deviceId,
        endpoint: ep,
        power: power,
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) {
        return;
      }
      await _pollAll(silent: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _sending.remove(gateway.id));
    }
  }

  Future<bool> _sendBrightness(
    LanGateway gateway,
    ManagedDevice device,
    ManagedEndpoint endpoint,
    int value,
  ) async {
    final ep = int.tryParse(endpoint.endpoint);
    if (ep == null || _sending.contains(gateway.id) || !device.online) {
      return false;
    }
    setState(() => _sending.add(gateway.id));
    try {
      await widget.api.sendSetBrightness(
        baseUrl: gateway.baseUrl,
        deviceId: device.deviceId,
        endpoint: ep,
        brightness: value,
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) {
        return false;
      }
      await _pollAll(silent: true);
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
      return false;
    } finally {
      if (mounted) setState(() => _sending.remove(gateway.id));
    }
  }

  Future<void> _openManagement(LanGateway gateway) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManagementScreen(gateway: gateway, api: widget.api),
      ),
    );
    if (mounted) unawaited(_pollAll(silent: true));
  }

  @override
  Widget build(BuildContext context) {
    final gateways = _gateways;
    final snapshots = gateways
        .map((gateway) => _snapshots[gateway.id])
        .whereType<GatewayManagementSnapshot>()
        .toList();
    final deviceCount = snapshots.fold<int>(
      0,
      (count, snapshot) => count + snapshot.devices.length,
    );
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF5EEAD4),
                            AppColors.accentBright,
                            AppColors.accent,
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.hub_rounded,
                        color: AppColors.onAccent,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TinyGate', style: AppTypography.heading),
                          Text(
                            gateways.isEmpty
                                ? '正在搜索局域网网关…'
                                : '${gateways.length} 台网关 · $deviceCount 个设备',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                    GlassIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: '刷新网关',
                      onPressed: () {
                        if (!widget.disableDiscovery) {
                          unawaited(_discovery.restart());
                        }
                        unawaited(_pollAll());
                      },
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      icon: Icons.add_rounded,
                      tooltip: '添加网关或配网',
                      size: 46,
                      active: true,
                      onPressed: _showAddSheet,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: gateways.isEmpty ? _emptyState() : _dashboard(gateways),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: Column(
            children: [
              const RadarIllustration(
                size: 150,
                compact: true,
                icon: Icons.hub_rounded,
              ),
              const SizedBox(height: 12),
              Text(
                '未发现局域网网关',
                style: AppTypography.title.copyWith(fontSize: 17),
              ),
              const SizedBox(height: 7),
              const Text(
                '确保手机与网关连接同一 Wi-Fi，也可以手动输入网关地址。',
                textAlign: TextAlign.center,
                style: AppTypography.body,
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: '扫码添加新网关',
                icon: Icons.qr_code_scanner_rounded,
                onPressed: _scanCode,
              ),
              const SizedBox(height: 10),
              SecondaryButton(
                label: '手动输入网关 IP',
                icon: Icons.lan_rounded,
                onPressed: _addByIp,
              ),
              const SizedBox(height: 14),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 1.7),
                  ),
                  SizedBox(width: 8),
                  Text('正在搜索局域网…', style: AppTypography.caption),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _dashboard(List<LanGateway> gateways) {
    final onlineDevices = <(LanGateway, ManagedDevice)>[];
    for (final gateway in gateways) {
      final snapshot = _snapshots[gateway.id];
      if (snapshot?.info.wifiConnected == true) {
        for (final device in snapshot!.devices) {
          onlineDevices.add((gateway, device));
        }
      }
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('我的设备', style: AppTypography.title),
              const SizedBox(height: 10),
              if (onlineDevices.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    gateways.any(
                          (g) => _snapshots[g.id]?.info.wifiConnected == true,
                        )
                        ? '网关已在线，暂未发现设备。可在配网页连接 BLE 终端或等待 Zigbee 设备上报。'
                        : '正在连接网关并加载设备…',
                    style: AppTypography.caption,
                  ),
                )
              else
                for (var i = 0; i < onlineDevices.length; i++) ...[
                  DeviceControlCard(
                    device: onlineDevices[i].$2,
                    gatewayBadge:
                        onlineDevices[i].$1.gatewayId ??
                        onlineDevices[i].$1.instanceName,
                    busy: _sending.contains(onlineDevices[i].$1.id),
                    onSetBrightness: (endpoint, value) => _sendBrightness(
                      onlineDevices[i].$1,
                      onlineDevices[i].$2,
                      endpoint,
                      value,
                    ),
                    onTogglePower: (endpoint, value) => unawaited(
                      _sendPower(
                        onlineDevices[i].$1,
                        onlineDevices[i].$2,
                        endpoint,
                        value,
                      ),
                    ),
                  ),
                  if (i != onlineDevices.length - 1) const SizedBox(height: 10),
                ],
              const SizedBox(height: 22),
              const Text('局域网网关', style: AppTypography.title),
              const SizedBox(height: 10),
              for (final gateway in gateways) ...[
                _GatewaySummary(
                  gateway: gateway,
                  snapshot: _snapshots[gateway.id],
                  error: _errors[gateway.id],
                  onTap: () => _openManagement(gateway),
                ),
                const SizedBox(height: 9),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GatewaySummary extends StatelessWidget {
  const _GatewaySummary({
    required this.gateway,
    required this.snapshot,
    required this.error,
    required this.onTap,
  });
  final LanGateway gateway;
  final GatewayManagementSnapshot? snapshot;
  final String? error;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GlassCard(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        const Icon(Icons.hub_rounded, color: AppColors.accentBright, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                snapshot?.info.gatewayId ??
                    gateway.gatewayId ??
                    gateway.instanceName,
                style: AppTypography.title.copyWith(fontSize: 14.5),
              ),
              const SizedBox(height: 3),
              Text(
                '${gateway.ip}:${gateway.port} · ${snapshot?.devices.length ?? 0} 个设备',
                style: AppTypography.monoText(
                  fontSize: 11.5,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
        PillBadge(
          label: snapshot?.info.wifiConnected == true ? '在线' : '离线',
          showDot: true,
          tone: snapshot?.info.wifiConnected == true
              ? PillTone.success
              : PillTone.warning,
          compact: true,
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
      ],
    ),
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Icon(icon, color: AppColors.accentBright),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: AppTypography.title.copyWith(fontSize: 14.5),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    ),
  );
}

class _GatewayIpForm extends StatefulWidget {
  const _GatewayIpForm();
  @override
  State<_GatewayIpForm> createState() => _GatewayIpFormState();
}

class _GatewayIpFormState extends State<_GatewayIpForm> {
  final _ip = TextEditingController();
  final _port = TextEditingController(text: '8080');
  @override
  void dispose() {
    _ip.dispose();
    _port.dispose();
    super.dispose();
  }

  void _submit() {
    final port = int.tryParse(_port.text);
    final ip = _ip.text.trim();
    if (ip.isEmpty || port == null || port < 1 || port > 65535) return;
    Navigator.pop(
      context,
      LanGateway(
        name: ip,
        hostname: ip,
        ip: ip,
        port: port,
        gatewayId: null,
        path: '/api/v1',
        firmware: null,
        instanceName: ip,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _ip,
        autofocus: true,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          labelText: '网关 IP 地址',
          hintText: '192.168.1.100',
          prefixIcon: Icon(Icons.router_rounded),
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _port,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: '端口',
          prefixIcon: Icon(Icons.settings_ethernet_rounded),
        ),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: '连接并加载设备',
        icon: Icons.link_rounded,
        onPressed: _submit,
      ),
    ],
  );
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
            style: AppTypography.monoText(fontSize: 13, color: AppColors.text),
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
