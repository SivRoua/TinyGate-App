/// A decoded `tg://prov?v=1&gw=<gateway_id>&t=<token>` setup code.
class ProvisioningCode {
  const ProvisioningCode({
    required this.gatewayId,
    required this.token,
    required this.raw,
  });

  final String gatewayId;
  final String token;
  final String raw;

  static const String scheme = 'tg';
  static const String host = 'prov';
  static const String version = '1';
  static const String bleNamePrefix = 'TinyGate-';

  static final RegExp _gatewayPattern = RegExp(r'^[A-Za-z0-9_-]{1,32}$');
  static final RegExp _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{1,24}$');
  static final RegExp _macTailPattern = RegExp(r'^[0-9a-fA-F]{4}$');

  /// Parse the QR payload from the gateway OLED. Returns `null` for anything
  /// that is not a v1 TinyGate provisioning code.
  static ProvisioningCode? tryParse(String input) {
    final raw = input.trim();
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.scheme.toLowerCase() != scheme ||
        uri.host.toLowerCase() != host) {
      return null;
    }
    final params = uri.queryParameters;
    if (params['v'] != version) return null;
    final gatewayId = params['gw'];
    final token = params['t'];
    if (gatewayId == null || token == null) return null;
    if (!_gatewayPattern.hasMatch(gatewayId)) return null;
    if (!_tokenPattern.hasMatch(token)) return null;
    return ProvisioningCode(
      gatewayId: gatewayId,
      token: token,
      raw: raw,
    );
  }

  /// The token starts with the MAC tail (`fe0b-43` -> `TinyGate-fe0b`).
  String get expectedBleName {
    final tail = token.split('-').first;
    if (_macTailPattern.hasMatch(tail)) {
      return '$bleNamePrefix${tail.toLowerCase()}';
    }
    return bleNamePrefix;
  }

  bool get hasExactBleName =>
      expectedBleName.length > bleNamePrefix.length;

  /// Match a scanned BLE advertiser against this provisioning session.
  bool matchesDevice({String? name, List<String> services = const []}) {
    final normalized = (name ?? '').trim().toLowerCase();
    if (normalized.isNotEmpty) {
      if (hasExactBleName) {
        return normalized == expectedBleName.toLowerCase();
      }
      return normalized.startsWith(bleNamePrefix.toLowerCase());
    }
    // Some Android stacks deliver the advertisement UUID before the scan
    // response with the name; accept that as a weaker match.
    return services.any(
      (service) => service.toLowerCase() == _provisioningServiceUuid,
    );
  }

  String get shortToken {
    final parts = token.split('-');
    if (parts.length < 2) return token;
    return '${parts.first} · #${parts.skip(1).join('-')}';
  }

  static const String _provisioningServiceUuid =
      '6f1a0001-7d3c-4c1e-9a7f-74696e796761';

  @override
  String toString() => 'ProvisioningCode($gatewayId, $token)';
}
