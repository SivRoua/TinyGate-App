import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:tiny_gate_app/models/lan_gateway.dart';
import 'package:tiny_gate_app/models/management_snapshot.dart';

void main() {
  test('parses mDNS service records into a management base URL', () {
    final service = nsd.Service(
      name: 'TinyGate-fe0b',
      type: '_tinygate._tcp',
      host: 'tinygate-fe0b.local.',
      port: 8080,
      addresses: [InternetAddress('192.168.5.227')],
      txt: {
        'gw': Uint8List.fromList(utf8.encode('tinygate-dev')),
        'path': Uint8List.fromList(utf8.encode('/api/v1')),
        'fw': Uint8List.fromList(utf8.encode('0.1.0')),
      },
    );
    final gateway = LanGateway.fromService(service);
    expect(gateway, isNotNull);
    expect(gateway!.gatewayId, 'tinygate-dev');
    expect(gateway.firmware, '0.1.0');
    expect(gateway.hostname, 'tinygate-fe0b.local');
    expect(gateway.baseUrl, 'http://192.168.5.227:8080/api/v1');
  });

  test('rejects services without a resolved IPv4 address or port', () {
    final service = nsd.Service(
      name: 'TinyGate-fe0b',
      type: '_tinygate._tcp',
      host: 'tinygate-fe0b.local',
      port: 8080,
      addresses: const [],
    );
    expect(LanGateway.fromService(service), isNull);
  });

  test('parses info and dynamic device properties', () {
    final snapshot = GatewayManagementSnapshot.fromJson(
      {
        'schema_version': 1,
        'gateway_id': 'tinygate-dev',
        'hostname': 'tinygate-fe0b',
        'instance_name': 'TinyGate-fe0b',
        'firmware': '0.1.0',
        'boot_id': 'boot_53',
        'boot_counter': 53,
        'wifi_connected': true,
        'ip': '192.168.5.227',
        'port': 8080,
        'zigbee_ready': true,
        'device_count': 1,
      },
      {
        'schema_version': 1,
        'devices': [
          {
            'device_id': 'zb_c8da29fffe0b5a64',
            'online': true,
            'endpoints': {
              '1': {
                'properties': {
                  'temperature': {
                    'value': 22.05,
                    'unit': 'degC',
                    'label': 'TEMP',
                    'display_unit': ' C',
                  },
                  'humidity': {
                    'value': 48.0,
                    'unit': '%RH',
                    'label': 'RH',
                    'display_unit': ' %RH',
                  },
                  'illuminance': {
                    'value': 912.5,
                    'unit': 'lux',
                    'label': 'LUX',
                    'display_unit': ' lx',
                  },
                },
              },
            },
          },
        ],
      },
    );
    expect(snapshot.info.gatewayId, 'tinygate-dev');
    expect(snapshot.info.wifiConnected, isTrue);
    expect(snapshot.info.zigbeeReady, isTrue);
    expect(snapshot.devices, hasLength(1));
    final device = snapshot.devices.first;
    expect(device.online, isTrue);
    expect(device.endpoints.first.properties, hasLength(3));
    final temperature = device.endpoints.first.properties.firstWhere(
      (property) => property.name == 'temperature',
    );
    expect(temperature.formattedValue, '22.05');
    expect(temperature.unit, 'degC');

    final humidity = ManagedProperty.fromJson('humidity', {
      'value': 48.0,
      'unit': '%RH',
      'label': 'RH',
      'display_unit': ' %RH',
    });
    expect(humidity.formattedValue, '48');

    final power = ManagedProperty.fromJson('power', {
      'value': true,
      'unit': '',
      'label': 'PWR',
      'display_unit': '',
    });
    expect(power.isBool, isTrue);
    expect(power.formattedValue, '开');
  });
}
