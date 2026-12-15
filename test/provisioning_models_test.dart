import 'package:flutter_test/flutter_test.dart';
import 'package:tiny_gate_app/models/provisioning_code.dart';
import 'package:tiny_gate_app/models/provisioning_protocol.dart';
import 'package:tiny_gate_app/models/terminal_binding.dart';

void main() {
  group('ProvisioningCode', () {
    test('parses a valid gateway QR payload', () {
      final code = ProvisioningCode.tryParse(
        'tg://prov?v=1&gw=tinygate-dev&t=fe0b-43',
      );
      expect(code, isNotNull);
      expect(code!.gatewayId, 'tinygate-dev');
      expect(code.token, 'fe0b-43');
      expect(code.expectedBleName, 'TinyGate-fe0b');
      expect(code.matchesDevice(name: 'TinyGate-fe0b'), isTrue);
      expect(code.matchesDevice(name: 'TinyGate-5f1c'), isFalse);
    });

    test('accepts a token without MAC tail as a prefix match', () {
      final code = ProvisioningCode.tryParse(
        'tg://prov?v=1&gw=tinygate-dev&t=demo',
      );
      expect(code!.expectedBleName, 'TinyGate-');
      expect(code.matchesDevice(name: 'TinyGate-fe0b'), isTrue);
      expect(code.matchesDevice(name: 'OtherDevice'), isFalse);
    });

    test('rejects wrong scheme, version, or missing fields', () {
      expect(ProvisioningCode.tryParse(''), isNull);
      expect(
        ProvisioningCode.tryParse('https://prov?v=1&gw=gw&t=fe0b-1'),
        isNull,
      );
      expect(
        ProvisioningCode.tryParse('tg://prov?v=2&gw=tinygate-dev&t=fe0b-1'),
        isNull,
      );
      expect(
        ProvisioningCode.tryParse('tg://prov?v=1&gw=tinygate-dev'),
        isNull,
      );
      expect(
        ProvisioningCode.tryParse('tg://prov?v=1&gw=bad gw&t=fe0b-1'),
        isNull,
      );
    });
  });

  group('credential validation', () {
    test('accepts closed and open networks within limits', () {
      expect(
        ProvisioningValidators.validateCredentials(
          'Reacher_net',
          'secret123',
        ).isValid,
        isTrue,
      );
      expect(
        ProvisioningValidators.validateCredentials('Guest', '').isValid,
        isTrue,
      );
    });

    test('rejects empty SSID and short passwords', () {
      final result = ProvisioningValidators.validateCredentials('', '1234');
      expect(result.ssidError, isNotNull);
      expect(result.passwordError, isNotNull);
    });

    test('counts UTF-8 bytes, not characters', () {
      final tooLongSsid = '网关' * 6; // 6 chars, 36 UTF-8 bytes
      final result = ProvisioningValidators.validateCredentials(
        tooLongSsid,
        '',
      );
      expect(result.ssidError, contains('32'));
    });

    test('maximum field sizes stay inside the 128-byte payload limit', () {
      final ssid = 'a' * 32;
      final password = 'b' * 63;
      final result = ProvisioningValidators.validateCredentials(ssid, password);
      expect(result.isValid, isTrue);
      expect(ssid.length + 1 + password.length, lessThanOrEqualTo(128));
    });
  });

  group('terminal commands', () {
    test('normalizes addresses and builds the contract command', () {
      expect(
        ProvisioningValidators.normalizeAddress('aabbccddeeff'),
        'AA:BB:CC:DD:EE:FF',
      );
      expect(
        ProvisioningValidators.normalizeAddress('AA:BB:CC:DD:EE:FF'),
        'AA:BB:CC:DD:EE:FF',
      );
      expect(
        ProvisioningValidators.validateTerminalAddress('aabbccddeeff'),
        isNull,
      );
      expect(
        ProvisioningValidators.validateTerminalAddress('aabbcc'),
        isNotNull,
      );
      expect(
        ProvisioningValidators.buildTerminalCommand(
          role: TerminalRole.controller,
          address: 'aabbccddeeff',
          addressType: AddressType.random,
        ),
        'controller AA:BB:CC:DD:EE:FF random',
      );
      expect(
        ProvisioningValidators.buildTerminalCommand(
          role: TerminalRole.sensor,
          address: 'AA:BB:CC:DD:EE:FF',
          addressType: AddressType.public,
        ),
        'sensor AA:BB:CC:DD:EE:FF public',
      );
    });
  });

  group('gateway notifications', () {
    test('parses Wi-Fi states', () {
      final connecting = parseGatewayNotification('{"state":"connecting"}');
      expect(connecting, isA<WifiNotification>());
      expect(
        (connecting as WifiNotification).state,
        WifiStatusState.connecting,
      );

      final online = parseGatewayNotification(
        '{"state":"online","ip":"192.168.5.227"}',
      ) as WifiNotification;
      expect(online.state, WifiStatusState.online);
      expect(online.ip, '192.168.5.227');

      final failed = parseGatewayNotification(
        '{"state":"failed","reason":"connect"}',
      ) as WifiNotification;
      expect(failed.state, WifiStatusState.failed);
      expect(failed.reason, 'connect');
      expect(wifiFailureMessage(failed.reason), contains('密码'));
    });

    test('parses terminal receipts', () {
      final receipt = parseGatewayNotification(
        '{"state":"terminal","result":"connecting"}',
      );
      expect(receipt, isA<TerminalNotification>());
      expect(
        (receipt as TerminalNotification).result,
        TerminalReceiptResult.connecting,
      );
      expect(
        (parseGatewayNotification(
          '{"state":"terminal","result":"invalid"}',
        ) as TerminalNotification).result,
        TerminalReceiptResult.invalid,
      );
    });

    test('parses link-state receipts with optional address', () {
      final connected = parseGatewayNotification(
        '{"state":"terminal","result":"connected","connection":1,"address":"3C:DC:75:72:3E:EE"}',
      ) as TerminalNotification;
      expect(connected.result, TerminalReceiptResult.connected);
      expect(connected.connection, 1);
      expect(connected.address, '3C:DC:75:72:3E:EE');

      final disconnected = parseGatewayNotification(
        '{"state":"terminal","result":"disconnected","address":"3C:DC:75:72:3E:EE"}',
      ) as TerminalNotification;
      expect(disconnected.result, TerminalReceiptResult.disconnected);
    });

    test('parses gateway scan status and compatible device records', () {
      final started = parseGatewayNotification(
        '{"state":"scan","result":"started"}',
      );
      expect(started, isA<ScanNotification>());
      expect((started as ScanNotification).state, ScanStatusState.started);

      final complete = parseGatewayNotification(
        '{"state":"scan","result":"complete","devices":2}',
      ) as ScanNotification;
      expect(complete.state, ScanStatusState.complete);
      expect(complete.devices, 2);

      final failed = parseGatewayNotification(
        '{"state":"scan","result":"failed","reason":"busy"}',
      ) as ScanNotification;
      expect(failed.state, ScanStatusState.failed);
      expect(scanFailureMessage(failed.reason), contains('稍后重试'));

      final deviceNote = parseGatewayNotification(
        '{"state":"scan_device","name":"TinyGate-LED-3ee4",'
        '"address":"3c:dc:75:72:3e:ee","type":"public",'
        '"role":"controller","rssi":-52}',
      ) as ScannedDeviceNotification;
      final device = deviceNote.device;
      expect(device.name, 'TinyGate-LED-3ee4');
      expect(device.address, '3C:DC:75:72:3E:EE');
      expect(device.addressType, AddressType.public);
      expect(device.role, TerminalRole.controller);
      expect(device.rssi, -52);
      expect(device.command, 'controller 3C:DC:75:72:3E:EE public');
    });

    test('parses brightness reports, applied values and failures', () {
      final reported = parseGatewayNotification(
        '{"state":"brightness","result":"reported","address":"3C:DC:75:72:3E:E6","value":0}',
      ) as BrightnessNotification;
      expect(reported.result, BrightnessResult.reported);
      expect(reported.address, '3C:DC:75:72:3E:E6');
      expect(reported.value, 0);

      final applied = parseGatewayNotification(
        '{"state":"brightness","result":"applied","address":"3c:dc:75:72:3e:e6","value":75}',
      ) as BrightnessNotification;
      expect(applied.result, BrightnessResult.applied);
      expect(applied.value, 75);

      final failed = parseGatewayNotification(
        '{"state":"brightness","result":"failed","address":"3C:DC:75:72:3E:E6","value":50,"reason":"confirm"}',
      ) as BrightnessNotification;
      expect(failed.result, BrightnessResult.failed);
      expect(failed.value, 50);
      expect(failed.reason, 'confirm');
      expect(brightnessFailureMessage(failed.reason), contains('确认'));

      expect(
        parseGatewayNotification(
          '{"state":"brightness","result":"applied","address":"3C:DC:75:72:3E:E6","value":101}',
        ),
        isNull,
      );
      expect(
        parseGatewayNotification(
          '{"state":"brightness","result":"applied","address":"bad","value":10}',
        ),
        isNull,
      );
    });

    test('ignores malformed or unknown payloads', () {
      expect(parseGatewayNotification('not json'), isNull);
      expect(parseGatewayNotification('{"state":"unknown"}'), isNull);
      expect(
        parseGatewayNotification('{"state":"terminal","result":"weird"}'),
        isNull,
      );
      expect(
        parseGatewayNotification('{"state":"scan","result":"weird"}'),
        isNull,
      );
      expect(
        parseGatewayNotification(
          '{"state":"scan_device","name":"x","address":"bad",'
          '"type":"public","role":"controller","rssi":-50}',
        ),
        isNull,
      );
      expect(
        parseGatewayNotification(
          '{"state":"brightness","result":"weird","address":"3C:DC:75:72:3E:E6"}',
        ),
        isNull,
      );
    });
  });
}
