// ignore_for_file: avoid_print
import 'dart:io';

import 'package:modem_mini/router/md5.dart';
import 'package:modem_mini/router/router_api.dart';

void main() {
  const scratch = r'C:\Users\Elite\.gemini\antigravity\brain\4703b9aa-b5e4-4c5d-aaec-04fb0f8ca074\scratch';

  final hash = md5Hex('admin');
  assert(hash == '21232f297a57a5a743894a0e4a801fc3', 'MD5 mismatch: $hash');
  print('OK MD5(admin) = $hash');

  final status = RouterApi.parseStatus(File('$scratch\\status.htm').readAsStringSync());
  assert(status.pppoeConnected == true, 'Expected PPPoE connected');
  assert(status.wanIp.isNotEmpty, 'Expected WAN IP');
  print('OK status: uptime=${status.uptime}, wanIp=${status.wanIp}, pppoe=${status.pppoeConnected}, down=${status.downstreamSpeed}, up=${status.upstreamSpeed}');

  final adsl = RouterApi.parseAdslStats(File('$scratch\\adslconfig.htm').readAsStringSync());
  assert(adsl.lineStatus == 'SHOWTIME.L0', 'Unexpected line status: ${adsl.lineStatus}');
  print('OK adsl: status=${adsl.lineStatus}, mode=${adsl.mode}, snr=${adsl.snrDown}/${adsl.snrUp}, att=${adsl.attenuationDown}/${adsl.attenuationUp}, crc=${adsl.crcErrors}');

  final devices = RouterApi.parseDhcpTable(File('$scratch\\dhcptbl.htm').readAsStringSync());
  assert(devices.isNotEmpty, 'Expected devices');
  print('OK devices: count=${devices.length}, first=${devices.first.displayName} (${devices.first.ip}, ${devices.first.macNoColons})');

  final filters = RouterApi.parseMacFilterTable(File('$scratch\\fw-macfilter.htm').readAsStringSync());
  assert(filters.isNotEmpty, 'Expected mac filters');
  print('OK macFilters: count=${filters.length}, first=${filters.first.id}:${filters.first.srcMac} (${filters.first.action})');

  final wifi = RouterApi.parseWifiBasic(File('$scratch\\wlbasic.htm').readAsStringSync());
  print('OK wifi: enabled=${wifi.enabled}, ssid=${wifi.ssid}, band=${wifi.band}, chan=${wifi.chan}');

  final cl = RouterApi.parseClientLimit(File('$scratch\\clientlimit.htm').readAsStringSync());
  print('OK clientLimit: enabled=${cl.enabled}, max=${cl.maxDevices}');

  final sp = RouterApi.parseSpeedLimit(File('$scratch\\ipqostc.htm').readAsStringSync());
  print('OK speedLimit: up=${sp.upTotalKbps}, down=${sp.downTotalKbps}');

  print('ALL PARSER CHECKS PASSED');
}
