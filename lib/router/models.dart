class ModemStatus {
  final String model;
  final String firmware;
  final String uptime;
  final String lanIp;
  final String dslMode;
  final String downstreamSpeed;
  final String upstreamSpeed;
  final String wanInterface;
  final String wanIp;
  final String wanDns;
  final String wanGateway;
  final String wanStatus;
  final bool pppoeConnected;
  final String pppoeNum;

  const ModemStatus({
    this.model = '',
    this.firmware = '',
    this.uptime = '',
    this.lanIp = '',
    this.dslMode = '',
    this.downstreamSpeed = '',
    this.upstreamSpeed = '',
    this.wanInterface = '',
    this.wanIp = '',
    this.wanDns = '',
    this.wanGateway = '',
    this.wanStatus = '',
    this.pppoeConnected = false,
    this.pppoeNum = '1',
  });
}

class AdslStats {
  final String lineStatus;
  final String mode;
  final String upStream;
  final String downStream;
  final String snrDown;
  final String snrUp;
  final String attenuationDown;
  final String attenuationUp;
  final String crcErrors;
  final String upPower;
  final String downPower;

  const AdslStats({
    this.lineStatus = '',
    this.mode = '',
    this.upStream = '',
    this.downStream = '',
    this.snrDown = '',
    this.snrUp = '',
    this.attenuationDown = '',
    this.attenuationUp = '',
    this.crcErrors = '',
    this.upPower = '',
    this.downPower = '',
  });
}

class ConnectedDevice {
  final String name;
  final String ip;
  final String mac;
  final String expiry;
  final String type;

  const ConnectedDevice({
    required this.name,
    required this.ip,
    required this.mac,
    required this.expiry,
    required this.type,
  });

  String get displayName => name.trim().isEmpty ? 'جهاز بدون اسم' : name.trim();
  String get macNoColons => mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
}

class MacFilterEntry {
  final String id;
  final String direction;
  final String srcMac;
  final String dstMac;
  final String action;

  const MacFilterEntry({
    required this.id,
    required this.direction,
    required this.srcMac,
    required this.dstMac,
    required this.action,
  });

  String get macNoColons => srcMac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
}

class WifiSettings {
  final bool enabled;
  final String ssid;
  final String password;
  final String band;
  final String chanWid;
  final String ctlBand;
  final String domain;
  final String chan;
  final String txPower;

  const WifiSettings({
    required this.enabled,
    required this.ssid,
    this.password = '',
    this.band = '10',
    this.chanWid = '1',
    this.ctlBand = '0',
    this.domain = '1',
    this.chan = '0',
    this.txPower = '0',
  });
}

class ClientLimitConfig {
  final bool enabled;
  final int maxDevices;

  const ClientLimitConfig({
    required this.enabled,
    required this.maxDevices,
  });
}

class SpeedLimitConfig {
  final int upTotalKbps;
  final int downTotalKbps;

  const SpeedLimitConfig({
    required this.upTotalKbps,
    required this.downTotalKbps,
  });
}
