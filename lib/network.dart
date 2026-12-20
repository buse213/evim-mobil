import 'api.dart';

class NetworkDevice {
  NetworkDevice({
    required this.mac,
    required this.ip,
    required this.hostname,
    required this.vendor,
    required this.kind,
    required this.randomMac,
    required this.label,
    required this.known,
    required this.online,
  });

  factory NetworkDevice.fromJson(Map<String, dynamic> json) => NetworkDevice(
    mac: json['mac'] as String,
    ip: json['ip'] as String,
    hostname: json['hostname'] as String,
    vendor: json['vendor'] as String,
    // Tarayıcının "bu bilgisayar" dediği, telefonda yanlış anlaşılmasın.
    kind: json['kind'] == 'bu bilgisayar'
        ? 'taramayı yapan bilgisayar'
        : json['kind'] as String,
    randomMac: json['random_mac'] as bool,
    label: json['label'] as String,
    known: json['known'] as bool,
    online: json['online'] as bool,
  );

  final String mac;
  final String ip;
  final String hostname;
  final String vendor;
  final String kind;
  final bool randomMac;
  final String label;
  final bool known;
  final bool online;

  String get title {
    if (label.isNotEmpty) return label;
    if (hostname.isNotEmpty) return hostname;
    if (kind.isNotEmpty && kind != '-') return kind;
    return vendor.isNotEmpty ? vendor : 'Bilinmeyen cihaz';
  }

  String get details => [
    if (kind.isNotEmpty && kind != '-' && kind != title) kind,
    if (vendor.isNotEmpty && vendor != title) vendor,
    if (randomMac) 'gizli MAC',
    ip,
  ].join(' • ');
}

class HomeNetwork {
  HomeNetwork({
    required this.paired,
    required this.lastReport,
    required this.devices,
  });

  factory HomeNetwork.fromJson(Map<String, dynamic> json) {
    final last = json['last_report'] as String?;
    return HomeNetwork(
      paired: json['paired'] as bool,
      lastReport: last == null ? null : DateTime.parse(last).toLocal(),
      devices: [
        for (final d in json['devices'] as List<dynamic>)
          NetworkDevice.fromJson(d as Map<String, dynamic>),
      ],
    );
  }

  final bool paired;
  final DateTime? lastReport;
  final List<NetworkDevice> devices;
}

extension NetworkApi on Api {
  Future<HomeNetwork> network(String homeId) async {
    final data = await send('GET', '/homes/$homeId/devices');
    return HomeNetwork.fromJson(data as Map<String, dynamic>);
  }

  Future<String> pairingCode(String homeId) async {
    final data = await send('POST', '/homes/$homeId/scanner/code');
    return (data as Map<String, dynamic>)['code'] as String;
  }

  Future<void> nameDevice(String homeId, String mac, String label) =>
      send('PATCH', '/homes/$homeId/devices/$mac', {'label': label});

  Future<void> forgetDevice(String homeId, String mac) =>
      send('DELETE', '/homes/$homeId/devices/$mac');
}