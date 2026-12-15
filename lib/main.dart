import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:universal_ble/universal_ble.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kDebugMode) {
    UniversalBle.setLogLevel(BleLogLevel.debug);
  }
  runApp(const TinyGateApp());
}
