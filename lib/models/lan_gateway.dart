import 'dart:convert';
import 'dart:io';

import 'package:nsd/nsd.dart' as nsd;

/// One TinyGate gateway discovered through mDNS (`_tinygate._tcp`).
class LanGateway {
  const LanGateway({
    required this.name,
    required this.hostname,
    required this.ip,
    required this.port,
    required this.gatewayId,
    required this.path,
    required this.firmware,
    required this.instanceName,
  });

  final String name;
  final String hostname;
  final String ip;
  final int port;
  final String? gatewayId;
  final String path;
  final String? firmware;
  final String instanceName;

  String get id => '$name|$ip:$port';

  String get baseUrl {
    final normalized = path.startsWith('/') ? path : '/$path';
    return 'http://$ip:$port$normalized';
  }

  static LanGateway? fromService(nsd.Service service) {
    final ip = _pickIpv4(service.addresses);
    final port = service.port;
    if (ip == null || port == null || port <= 0) return null;
    final txt = <String, String>{};
    final rawTxt = service.txt;
    if (rawTxt != null) {
      for (final entry in rawTxt.entries) {
        final bytes = entry.value;
        txt[entry.key] = bytes == null
            ? ''
            : utf8.decode(bytes, allowMalformed: true).trim();
      }
    }
    final displayName = (service.name ?? '').trim();
    final instanceName = displayName.isEmpty
        ? (service.host ?? ip)
        : displayName;
    final host = (service.host ?? ip).replaceAll(RegExp(r'\.$'), '');
    return LanGateway(
      name: instanceName,
      hostname: host,
      ip: ip,
      port: port,
      gatewayId: txt['gw']?.isNotEmpty == true ? txt['gw'] : null,
      path: txt['path']?.isNotEmpty == true ? txt['path']! : '/api/v1',
      firmware: txt['fw']?.isNotEmpty == true ? txt['fw'] : null,
      instanceName: instanceName,
    );
  }

  static String? _pickIpv4(List<InternetAddress>? addresses) {
    if (addresses == null || addresses.isEmpty) return null;
    for (final address in addresses) {
      if (address.type == InternetAddressType.IPv4) return address.address;
    }
    return addresses.first.address;
  }
}
