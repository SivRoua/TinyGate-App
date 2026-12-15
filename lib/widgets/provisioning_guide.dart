import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'app_sheet.dart';
import 'glass_card.dart';

Future<void> showProvisioningGuide(BuildContext context) {
  return showAppSheet<void>(
    context: context,
    title: '配网指引',
    subtitle: 'TinyGate BLE 本地配网 · 协议 v1',
    builder: (context) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GuideStep(
            number: '01',
            icon: Icons.qr_code_scanner_rounded,
            title: '扫描网关二维码',
            body: '网关在无 Wi-Fi 且无 BLE 终端时，会把配网码显示在 OLED 上。用本应用扫描即可开始。',
          ),
          SizedBox(height: 14),
          _GuideStep(
            number: '02',
            icon: Icons.bluetooth_searching_rounded,
            title: '自动连接 BLE 网关',
            body: '应用会根据令牌匹配 TinyGate-xxxx 广播名，连接后校验配网服务并订阅状态通知。',
          ),
          SizedBox(height: 14),
          _GuideStep(
            number: '03',
            icon: Icons.wifi_password_rounded,
            title: '写入 2.4 GHz Wi-Fi',
            body: '输入 Wi-Fi 名称与密码，网关连接成功并拿到 IP 后会撤下二维码、恢复状态页。',
          ),
          SizedBox(height: 14),
          _GuideStep(
            number: '04',
            icon: Icons.sensors_rounded,
            title: '接入 BLE 终端',
            body: '联网后在同一条 BLE 会话中下发传感器或控制器地址，网关会主动连接该外设。',
          ),
          SizedBox(height: 22),
          Text('常见问题', style: AppTypography.title),
          SizedBox(height: 10),
          _FaqItem(
            question: '搜索不到网关？',
            answer: '确认网关屏幕仍显示二维码、手机蓝牙已开启，并让手机距离网关 1 米以内。若网关已联网，二维码会自动撤下。',
          ),
          SizedBox(height: 8),
          _FaqItem(
            question: '一直停在“正在连接 Wi-Fi”？',
            answer: '请确认路由器为 2.4 GHz 频段、SSID 与密码无误并开启 DHCP。密码为 8–63 位，开放网络请留空。',
          ),
          SizedBox(height: 8),
          _FaqItem(
            question: '终端接入失败？',
            answer: '确认终端已上电并处于 BLE 广播状态，地址为 12 位十六进制；如果找不到，可尝试切换公共地址 / 随机地址。',
          ),
        ],
      );
    },
  );
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
  });

  final String number;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.24)),
          ),
          child: Icon(icon, size: 20, color: AppColors.accentBright),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    number,
                    style: AppTypography.monoText(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentBright,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, style: AppTypography.title)),
                ],
              ),
              const SizedBox(height: 4),
              Text(body, style: AppTypography.caption),
            ],
          ),
        ),
      ],
    );
  }
}

class _FaqItem extends StatelessWidget {
  const _FaqItem({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return SoftPanel(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: AppTypography.label.copyWith(
              color: AppColors.text,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(answer, style: AppTypography.caption),
        ],
      ),
    );
  }
}
