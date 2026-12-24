import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'md5.dart';
import 'models.dart';

/// Direct HTTP client for TP-Link TD-W8961N v5 (RTK Web 0.9 firmware).
/// Zero third-party packages; uses dart:io HttpClient directly over local Wi-Fi.
class RouterApi {
  String host;
  final HttpClient _client;

  RouterApi({this.host = '192.168.1.1'}) : _client = HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 12);
    _client.idleTimeout = const Duration(seconds: 15);
  }

  Uri _uri(String path) => Uri.parse('http://$host/$path');

  Future<String> _get(String path, {Duration timeout = const Duration(seconds: 20)}) async {
    final req = await _client.getUrl(_uri(path)).timeout(timeout);
    req.headers.set('Accept', 'text/html,*/*');
    final res = await req.close().timeout(timeout);
    final body = await res.transform(utf8.decoder).join().timeout(timeout);
    if (body.contains('login.cgi') && !path.startsWith('login')) {
      throw const RouterAuthException('انتهت الجلسة، أعد تسجيل الدخول.');
    }
    return body;
  }

  Future<String> _postForm(
    String path,
    Map<String, String> fields, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final encoded = fields.entries
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final bytes = utf8.encode(encoded);

    final req = await _client.postUrl(_uri(path)).timeout(timeout);
    req.headers.contentType = ContentType('application', 'x-www-form-urlencoded');
    req.headers.contentLength = bytes.length;
    req.add(bytes);

    final res = await req.close().timeout(timeout);
    return res.transform(utf8.decoder).join().timeout(timeout);
  }

  /// Logs in using lowercase MD5 of username and password as required by login.htm.
  Future<bool> login(String username, String password) async {
    final body = await _postForm('login.cgi', {
      'usernameEncrypt': md5Hex(username),
      'passwordEncrypt': md5Hex(password),
      'submit.htm?login.htm': 'Send',
    });
    return body.contains('index.htm');
  }

  Future<void> logout() async {
    await _postForm('logout.cgi', {
      'logout': 'LOGOUT',
      'submit.htm?index.htm': 'Send',
    });
  }

  Future<void> saveConfig() async {
    await _postForm('form2AttenSave.cgi', {
      'submit.htm?index.htm': 'Send',
    });
  }

  Future<void> reboot() async {
    try {
      await _postForm('form2Reboot.cgi', {
        'save': 'Reboot',
        'submit.htm?reboot.htm': 'Send',
      }, timeout: const Duration(seconds: 8));
    } catch (_) {
      // Router drops connection immediately while rebooting.
    }
  }

  Future<ModemStatus> fetchStatus() async {
    final html = await _get('status.htm');
    return parseStatus(html);
  }

  Future<void> setPppoeConnection({required String pppoeNum, required bool connect}) async {
    await _postForm('form2WebRefresh.cgi', {
      'pppoenum': pppoeNum,
      'connect': connect ? 'connect' : 'disconnect',
      'submit.htm?status.htm': 'Send',
    });
  }

  Future<AdslStats> fetchAdslStats() async {
    final html = await _get('adslconfig.htm');
    return parseAdslStats(html);
  }

  Future<void> retrainAdsl() async {
    await _postForm('form2adslretrain.cgi', {
      'retrain': '1',
      'retrainx': 'Retrain',
      'submit.htm?adslconfig.htm': 'Send',
    });
  }

  /// Note: On TD-W8961N v5, dhcptbl.htm can take ~25-30 seconds to respond.
  Future<List<ConnectedDevice>> fetchDevices() async {
    final html = await _get('dhcptbl.htm', timeout: const Duration(seconds: 45));
    return parseDhcpTable(html);
  }

  Future<List<MacFilterEntry>> fetchMacFilters() async {
    final html = await _get('fw-macfilter.htm');
    return parseMacFilterTable(html);
  }

  Future<void> blockMac(String mac) async {
    final clean = mac.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
    if (clean.length != 12) {
      throw const FormatException('عنوان MAC غير صالح');
    }
    await _postForm('form2filterfwd.cgi', {
      'dir': '0', // outgoing
      'filterMode': '0', // deny
      'srcmacaddr': clean,
      'dstmacaddr': '',
      'addFilterMac': 'Add ',
      'submit.htm?fw-macfilter.htm': 'Send',
    });
  }

  Future<void> unblockMacById(String id) async {
    await _postForm('form2filterdel.cgi', {
      'selectbox': '$id,',
      'deleteSelFilterMac': 'Delete',
      'submit.htm?fw-macfilter.htm': 'Send',
    });
  }

  Future<WifiSettings> fetchWifiSettings() async {
    final basicHtml = await _get('wlbasic.htm');
    return parseWifiBasic(basicHtml);
  }

  Future<void> updateWifiBasic({
    required bool enabled,
    required String ssid,
    required WifiSettings current,
  }) async {
    final fields = <String, String>{
      'band': current.band,
      'mode': '0',
      'ssid': ssid,
      'chanwid': current.chanWid,
      'ctlband': current.ctlBand,
      'domain': current.domain,
      'chan': current.chan,
      'txpower': current.txPower,
      'basicrates': '0',
      'operrates': '0',
      'save': 'Apply Changes',
      'submit.htm?wlbasic.htm': 'Send',
    };
    if (!enabled) {
      fields['wlanDisabled'] = 'ON';
    }
    await _postForm('form2WlanSetup.cgi', fields);
  }

  Future<void> updateWifiPassword(String newPassword) async {
    if (newPassword.length < 8 || newPassword.length > 63) {
      throw const FormatException('كلمة سر الواي فاي يجب أن تكون بين 8 و63 حرفاً');
    }
    await _postForm('form2WlEncrypt.cgi', {
      'wlanDisabled': 'OFF',
      'wpaSSID': '0',
      'method': '4', // WPA2 Mixed/AES default on TD-W8961N v5
      'wpaAuth': '2', // PSK
      'pskFormat': '0', // Passphrase
      'pskValue': newPassword,
      'checkWPS2': '1',
      'save': 'Apply Changes',
      'submit.htm?wlwpa.htm': 'Send',
    });
  }

  Future<ClientLimitConfig> fetchClientLimit() async {
    final html = await _get('clientlimit.htm');
    return parseClientLimit(html);
  }

  Future<void> updateClientLimit({required bool enabled, required int maxDevices}) async {
    final clamped = maxDevices.clamp(1, 32);
    await _postForm('form2clientlimit.cgi', {
      'limitcap': enabled ? '1' : '0',
      'numtextwindow': enabled ? clamped.toString() : '',
      'submit.htm?clientlimit.htm': 'Send',
    });
  }

  Future<SpeedLimitConfig> fetchSpeedLimit() async {
    final html = await _get('ipqostc.htm');
    return parseSpeedLimit(html);
  }

  Future<void> updateTotalSpeedLimit({required int upKbps, required int downKbps}) async {
    await _postForm('form2IPQoSTc.cgi', {
      'total': upKbps.clamp(0, 999999).toString(),
      'downtotal': downKbps.clamp(0, 999999).toString(),
      'applyItflimit': 'Apply',
      'submit.htm?ipqostc.htm': 'Send',
    });
  }

  void dispose() => _client.close(force: true);

  // ---------------------- HTML Parsers (tested against real router HTML) ----------------------

  static String _stripTags(String s) => s
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ', ')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static Map<String, String> _parseThTdMap(String html) {
    final map = <String, String>{};
    final rowRe = RegExp(r'<th[^>]*>(.*?)</th>\s*<td[^>]*>(.*?)</td>',
        caseSensitive: false, dotAll: true);
    for (final m in rowRe.allMatches(html)) {
      final key = _stripTags(m.group(1) ?? '');
      final val = _stripTags(m.group(2) ?? '');
      if (key.isNotEmpty && !map.containsKey(key)) {
        map[key] = val;
      }
    }
    return map;
  }

  static ModemStatus parseStatus(String html) {
    final kv = _parseThTdMap(html);

    String wanIf = '';
    String wanIp = '';
    String wanDns = '';
    String wanGw = '';
    String wanStatus = '';
    bool pppoeUp = false;
    String pppoeNum = '1';

    final pppoeMatch = RegExp(
      r'submitPPPoe\([^,]+,\s*[\x27"](\d+)[\x27"]\s*,\s*[\x27"](\w+)[\x27"]',
      caseSensitive: false,
    ).firstMatch(html);
    if (pppoeMatch != null) {
      pppoeNum = pppoeMatch.group(1) ?? '1';
      pppoeUp = (pppoeMatch.group(2) ?? '').toLowerCase() == 'disconnect';
    }

    final wanRowMatch = RegExp(
      r'<TR>\s*<TD[^>]*>(pppoe\d*|nas\d*|mer\d*)</TD>(.*?)</TR>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);
    if (wanRowMatch != null) {
      final fullRow = '<TD>${wanRowMatch.group(1)}</TD>${wanRowMatch.group(2)}';
      final cells = RegExp(r'<TD[^>]*>(.*?)</TD>', caseSensitive: false, dotAll: true)
          .allMatches(fullRow)
          .map((m) => _stripTags(m.group(1) ?? ''))
          .toList();
      if (cells.length >= 9) {
        wanIf = cells[0];
        wanIp = cells[5];
        wanDns = cells[6];
        wanGw = cells[7];
        wanStatus = cells[8];
      }
    }

    return ModemStatus(
      model: kv['Alias Name'] ?? 'TD-W8961N v5',
      firmware: kv['Firmware Version'] ?? '',
      uptime: kv['Uptime'] ?? '',
      lanIp: kv['IP Address'] ?? '192.168.1.1',
      dslMode: kv['Operational Status'] ?? '',
      upstreamSpeed: kv['Upstream Speed'] ?? '',
      downstreamSpeed: kv['Downstream Speed'] ?? '',
      wanInterface: wanIf,
      wanIp: wanIp,
      wanDns: wanDns,
      wanGateway: wanGw,
      wanStatus: wanStatus,
      pppoeConnected: pppoeUp || wanStatus.toLowerCase().startsWith('up'),
      pppoeNum: pppoeNum,
    );
  }

  static AdslStats parseAdslStats(String html) {
    final kv = _parseThTdMap(html);
    return AdslStats(
      lineStatus: kv['Adsl Line Status'] ?? '',
      mode: kv['Adsl Mode'] ?? '',
      upStream: kv['Up Stream'] ?? '',
      downStream: kv['Down Stream'] ?? '',
      attenuationDown: kv['Attenuation Down Stream'] ?? '',
      attenuationUp: kv['Attenuation Up Stream'] ?? '',
      snrDown: kv['SNR Margin Down Stream'] ?? '',
      snrUp: kv['SNR Margin Up Stream'] ?? '',
      crcErrors: kv['CRC Errors'] ?? '',
      upPower: kv['Up Output Power'] ?? '',
      downPower: kv['Down Output Power'] ?? '',
    );
  }

  static List<ConnectedDevice> parseDhcpTable(String html) {
    final result = <ConnectedDevice>[];
    final rowRe = RegExp(r'<tr[^>]*>(.*?)</tr>', caseSensitive: false, dotAll: true);
    final tdRe = RegExp(r'<td[^>]*>(.*?)</td>', caseSensitive: false, dotAll: true);

    for (final row in rowRe.allMatches(html)) {
      final cells = tdRe.allMatches(row.group(1) ?? '').map((m) => _stripTags(m.group(1) ?? '')).toList();
      if (cells.length >= 5 && RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(cells[1])) {
        result.add(ConnectedDevice(
          name: cells[0],
          ip: cells[1],
          mac: cells[2],
          expiry: cells[3],
          type: cells[4],
        ));
      }
    }
    return result;
  }

  static List<MacFilterEntry> parseMacFilterTable(String html) {
    final result = <MacFilterEntry>[];
    final rowRe = RegExp(r'<tr[^>]*>(.*?)</tr>', caseSensitive: false, dotAll: true);
    final tdRe = RegExp(r'<td[^>]*>(.*?)</td>', caseSensitive: false, dotAll: true);
    final valRe = RegExp(r'name\s*=\s*["\x27]?argm["\x27]?[^>]*value\s*=\s*["\x27]?(\d+)["\x27]?',
        caseSensitive: false);

    for (final row in rowRe.allMatches(html)) {
      final rowHtml = row.group(1) ?? '';
      final idMatch = valRe.firstMatch(rowHtml);
      if (idMatch == null) continue;
      final cells = tdRe.allMatches(rowHtml).map((m) => _stripTags(m.group(1) ?? '')).toList();
      if (cells.length >= 5) {
        result.add(MacFilterEntry(
          id: idMatch.group(1) ?? '',
          direction: cells[1],
          srcMac: cells[2],
          dstMac: cells[3],
          action: cells[4],
        ));
      }
    }
    return result;
  }

  static String _selectedOption(String html, String selectName, String fallback) {
    final selRe = RegExp(
      '<select[^>]*name=["\x27]?$selectName["\x27]?[^>]*>(.*?)</select>',
      caseSensitive: false,
      dotAll: true,
    );
    final sel = selRe.firstMatch(html);
    if (sel == null) return fallback;
    final optRe = RegExp(r'<option[^>]*selected[^>]*value=["\x27]?([^"\x27\s>]+)|<option[^>]*value=["\x27]?([^"\x27\s>]+)[^>]*selected',
        caseSensitive: false);
    final opt = optRe.firstMatch(sel.group(1) ?? '');
    return opt?.group(1) ?? opt?.group(2) ?? fallback;
  }

  static WifiSettings parseWifiBasic(String html) {
    final ssidMatch = RegExp(
      r'name\s*=\s*["\x27]?ssid["\x27]?[^>]*value\s*=\s*["\x27]([^"\x27]*)["\x27]',
      caseSensitive: false,
    ).firstMatch(html);
    final disabledChecked = RegExp(
      r'name\s*=\s*["\x27]?wlanDisabled["\x27]?[^>]*checked|wlanDisabled\.checked\s*=\s*true',
      caseSensitive: false,
    ).hasMatch(html);

    return WifiSettings(
      enabled: !disabledChecked,
      ssid: ssidMatch?.group(1)?.trim() ?? '',
      band: _selectedOption(html, 'band', '10'),
      chanWid: _selectedOption(html, 'chanwid', '1'),
      ctlBand: _selectedOption(html, 'ctlband', '0'),
      domain: _selectedOption(html, 'domain', '1'),
      chan: _selectedOption(html, 'chan', '0'),
      txPower: _selectedOption(html, 'txpower', '0'),
    );
  }

  static ClientLimitConfig parseClientLimit(String html) {
    final enabled = RegExp(r'limitcap\[1\]\.checked\s*=\s*true', caseSensitive: false).hasMatch(html);
    final maxMatch = RegExp(r'numtextwindow\.value\s*=\s*["\x27](\d+)["\x27]', caseSensitive: false).firstMatch(html);
    return ClientLimitConfig(
      enabled: enabled,
      maxDevices: int.tryParse(maxMatch?.group(1) ?? '4') ?? 4,
    );
  }

  static SpeedLimitConfig parseSpeedLimit(String html) {
    final upMatch = RegExp(r'name\s*=\s*["\x27]?total["\x27]?[^>]*value\s*=\s*["\x27]?(\d+)["\x27]?',
        caseSensitive: false).firstMatch(html);
    final downMatch = RegExp(r'name\s*=\s*["\x27]?downtotal["\x27]?[^>]*value\s*=\s*["\x27]?(\d+)["\x27]?',
        caseSensitive: false).firstMatch(html);
    return SpeedLimitConfig(
      upTotalKbps: int.tryParse(upMatch?.group(1) ?? '0') ?? 0,
      downTotalKbps: int.tryParse(downMatch?.group(1) ?? '0') ?? 0,
    );
  }
}

class RouterAuthException implements Exception {
  final String message;
  const RouterAuthException(this.message);
  @override
  String toString() => message;
}
