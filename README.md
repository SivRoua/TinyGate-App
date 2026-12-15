# TinyGate App

TinyGate 网关的 Flutter 配网客户端（Android / iOS）：扫描网关 OLED 上的二维码，通过 BLE 写入 Wi-Fi 凭据，并在联网后继续绑定 BLE 传感器 / 控制器终端。

协议来源：[`TinyGate/contracts/provisioning.md`](../TinyGate/contracts/provisioning.md)

## 功能

- **扫描配网码**：`mobile_scanner` 扫描 `tg://prov?v=1&gw=<gateway_id>&t=<token>`，支持手电筒、非法二维码提示、相机权限引导，也支持手动输入 / 粘贴配网码。
- **BLE 自动连接**：根据令牌前缀匹配 `TinyGate-xxxx` 广播（例如 `fe0b-43` → `TinyGate-fe0b`），校验 GATT 服务 `6f1a0001-...` 与三个特征，订阅状态通知。Android 使用 legacy scan 以兼容 ESP32-C6 的 legacy 广播。
- **Wi-Fi 配网**：校验 SSID（1–32 字节）与密码（0 或 8–63 字节）后写入 `6f1a0002-...`，实时展示 `connecting / online / failed` 状态与网关 IP；成功后提示二维码已撤下。
- **BLE 终端接入**：Wi-Fi 联网后解锁，选择传感器 / 控制器、输入 12 位十六进制地址与 `public` / `random` 类型，写入 `6f1a0004-...` 并展示网关回执（`connecting / failed / invalid`）。
- **状态页视觉**：深空极光背景、磨砂玻璃卡片、自定义雷达动画、三步进度条、Plus Jakarta Sans + JetBrains Mono 字体（随包内置，无运行时字体下载），适配小屏 / 大屏 / 横屏、系统大字体与“减少动态效果”。

## 目录

```
lib/
  app.dart                       应用入口与系统栏样式
  models/
    provisioning_code.dart       二维码载荷解析、BLE 名匹配
    provisioning_protocol.dart   UUID、校验、指令构造、状态 JSON 解析
    terminal_binding.dart        终端类型 / 地址类型 / 绑定状态
  services/
    ble_provisioning_service.dart BLE 会话状态机（扫描→连接→订阅→写入→回执）
  screens/
    home_screen.dart             首页、手动输入、配网指引
    scanner_screen.dart          扫码页（相机 + 取景框遮罩 + 权限错误页）
    setup_screen.dart            配网工作台（连接状态、Wi-Fi、终端）
  widgets/                       玻璃卡片、按钮、雷达、进度、弹层等
  theme/app_theme.dart           语义色板与字体
android/ ios/                    平台工程与权限声明
test/                            协议解析与校验单元测试
```

## 运行与构建

需要 Flutter 3.50+（Dart 3.14+）。

```bash
flutter pub get
flutter test
flutter analyze
flutter run                 # 连接 Android 真机（需要 BLE 与相机）
flutter build apk --release # 输出 build/app/outputs/flutter-apk/app-release.apk
```

> BLE 与相机都需要真机验证；模拟器没有 BLE 外设能力。

## 平台权限

- **Android**：`BLUETOOTH_SCAN`（`neverForLocation`）、`BLUETOOTH_CONNECT`、旧版 `BLUETOOTH/BLUETOOTH_ADMIN/ACCESS_FINE_LOCATION`（≤ Android 11）、`CAMERA`。
- **iOS**：`NSCameraUsageDescription`、`NSBluetoothAlwaysUsageDescription`、`NSBluetoothPeripheralUsageDescription`。

## 依赖

- [`universal_ble`](https://pub.dev/packages/universal_ble)（BSD-3-Clause）：跨平台 BLE 扫描 / 连接 / GATT。
- [`mobile_scanner`](https://pub.dev/packages/mobile_scanner)（BSD-3-Clause）：二维码扫描。

## 验证状态

- `flutter analyze`：无问题
- `flutter test`：单元测试覆盖二维码解析、凭据字节校验、地址规范化 / 指令构造、状态 JSON 解析
- 网关实机链路已由 `TinyGate/tools/ble_prov_test.py` 在 ESP32-C6 上验证；手机端 BLE / 相机交互需在真机上走一遍完整流程
