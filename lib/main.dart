import 'package:flutter/material.dart';

import 'router/models.dart';
import 'router/router_api.dart';

void main() {
  runApp(const ModemMiniApp());
}

class ModemMiniApp extends StatelessWidget {
  const ModemMiniApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'إدارة المودم',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF00695C),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF26A69A),
        brightness: Brightness.dark,
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _hostCtrl = TextEditingController(text: '192.168.1.1');
  final _userCtrl = TextEditingController(text: 'admin');
  final _passCtrl = TextEditingController(text: 'admin');
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _hostCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _doLogin() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = RouterApi(host: _hostCtrl.text.trim());
    try {
      final ok = await api.login(_userCtrl.text.trim(), _passCtrl.text);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => HomeScreen(api: api)),
        );
      } else {
        api.dispose();
        setState(() => _error = 'فشل تسجيل الدخول: تأكد من اسم المستخدم وكلمة المرور.');
      }
    } catch (e) {
      api.dispose();
      if (!mounted) return;
      setState(() => _error = 'تعذر الاتصال بالمودم. تأكد أنك متصل بشبكة الواي فاي.\n$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.router_rounded, size: 64, color: cs.primary),
                  const SizedBox(height: 12),
                  Text(
                    'إدارة المودم',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'TP-Link TD-W8961N v5',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _hostCtrl,
                    keyboardType: TextInputType.url,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'عنوان المودم (IP)',
                      prefixIcon: Icon(Icons.lan_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _userCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'اسم المستخدم',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passCtrl,
                    obscureText: _obscure,
                    textDirection: TextDirection.ltr,
                    onSubmitted: (_) => _loading ? null : _doLogin(),
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: cs.error), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _loading ? null : _doLogin,
                    icon: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login_rounded),
                    label: Text(_loading ? 'جارٍ الدخول...' : 'دخول'),
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final RouterApi api;
  const HomeScreen({super.key, required this.api});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void dispose() {
    widget.api.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _logout() async {
    try {
      await widget.api.logout();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      StatusTab(api: widget.api, onMessage: _snack),
      DevicesTab(api: widget.api, onMessage: _snack),
      WifiTab(api: widget.api, onMessage: _snack),
      LimitsTab(api: widget.api, onMessage: _snack),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المودم'),
        actions: [
          IconButton(
            tooltip: 'حفظ الإعدادات بشكل دائم',
            icon: const Icon(Icons.save_outlined),
            onPressed: () async {
              try {
                await widget.api.saveConfig();
                _snack('تم حفظ الإعدادات بشكل دائم.');
              } catch (e) {
                _snack('فشل الحفظ: $e', error: true);
              }
            },
          ),
          IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const Icon(Icons.logout_rounded),
            onPressed: _logout,
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'الحالة'),
          NavigationDestination(icon: Icon(Icons.devices_outlined), selectedIcon: Icon(Icons.devices), label: 'الأجهزة'),
          NavigationDestination(icon: Icon(Icons.wifi_outlined), selectedIcon: Icon(Icons.wifi), label: 'الواي فاي'),
          NavigationDestination(icon: Icon(Icons.speed_outlined), selectedIcon: Icon(Icons.speed), label: 'التحكم'),
        ],
      ),
    );
  }
}

typedef MessageCallback = void Function(String message, {bool error});

class StatusTab extends StatefulWidget {
  final RouterApi api;
  final MessageCallback onMessage;
  const StatusTab({super.key, required this.api, required this.onMessage});

  @override
  State<StatusTab> createState() => _StatusTabState();
}

class _StatusTabState extends State<StatusTab> {
  ModemStatus? _status;
  AdslStats? _adsl;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final status = await widget.api.fetchStatus();
      final adsl = await widget.api.fetchAdslStats();
      if (!mounted) return;
      setState(() {
        _status = status;
        _adsl = adsl;
      });
    } catch (e) {
      widget.onMessage('تعذر تحديث الحالة: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmAndRun(String title, String body, Future<void> Function() action, String okMsg) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await action();
      widget.onMessage(okMsg);
      _refresh();
    } catch (e) {
      widget.onMessage('فشلت العملية: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = _status;
    final adsl = _adsl;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        st?.pppoeConnected == true ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                        color: st?.pppoeConnected == true ? Colors.green : Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        st?.pppoeConnected == true ? 'الإنترنت متصل' : 'الإنترنت غير متصل',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  _InfoRow('وقت التشغيل', st?.uptime ?? '-'),
                  _InfoRow('عنوان IP', st?.wanIp ?? '-'),
                  _InfoRow('البوابة', st?.wanGateway ?? '-'),
                  _InfoRow('DNS', st?.wanDns ?? '-'),
                  _InfoRow('حالة الاتصال', st?.wanStatus ?? '-'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('جودة خط ADSL', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(child: _MetricTile('سرعة التحميل', adsl?.downStream ?? st?.downstreamSpeed ?? '-')),
                      Expanded(child: _MetricTile('سرعة الرفع', adsl?.upStream ?? st?.upstreamSpeed ?? '-')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _InfoRow('حالة الخط', adsl?.lineStatus ?? '-'),
                  _InfoRow('النمط', adsl?.mode ?? st?.dslMode ?? '-'),
                  _InfoRow('SNR (تحميل / رفع)', '${adsl?.snrDown ?? '-'} / ${adsl?.snrUp ?? '-'} dB'),
                  _InfoRow('Attenuation (تحميل / رفع)', '${adsl?.attenuationDown ?? '-'} / ${adsl?.attenuationUp ?? '-'} dB'),
                  _InfoRow('أخطاء CRC', adsl?.crcErrors ?? '-'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('إجراءات سريعة', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: st == null
                    ? null
                    : () => _confirmAndRun(
                          st.pppoeConnected ? 'قطع PPPoE' : 'إعادة ربط PPPoE',
                          st.pppoeConnected ? 'هل تريد قطع اتصال الإنترنت المؤقت؟' : 'هل تريد إعادة ربط اتصال PPPoE؟',
                          () => widget.api.setPppoeConnection(pppoeNum: st.pppoeNum, connect: !st.pppoeConnected),
                          st.pppoeConnected ? 'تم إرسال أمر القطع.' : 'تم إرسال أمر إعادة الربط.',
                        ),
                icon: Icon(st?.pppoeConnected == true ? Icons.link_off : Icons.link),
                label: Text(st?.pppoeConnected == true ? 'قطع PPPoE' : 'وصل PPPoE'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _confirmAndRun(
                  'إعادة مزامنة ADSL',
                  'سيتم فصل خط DSL لثوانٍ لإعادة المزامنة.',
                  () => widget.api.retrainAdsl(),
                  'تم إرسال أمر إعادة المزامنة.',
                ),
                icon: const Icon(Icons.sync_rounded),
                label: const Text('مزامنة ADSL'),
              ),
              FilledButton.tonalIcon(
                onPressed: () async {
                  try {
                    await widget.api.saveConfig();
                    widget.onMessage('تم حفظ الإعدادات بشكل دائم.');
                  } catch (e) {
                    widget.onMessage('فشل الحفظ: $e', error: true);
                  }
                },
                icon: const Icon(Icons.save_outlined),
                label: const Text('حفظ الإعدادات'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                onPressed: () => _confirmAndRun(
                  'إعادة تشغيل المودم',
                  'سيُفصل الإنترنت والواي فاي لمدة دقيقة تقريباً.',
                  () => widget.api.reboot(),
                  'تم إرسال أمر إعادة التشغيل.',
                ),
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('إعادة التشغيل'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DevicesTab extends StatefulWidget {
  final RouterApi api;
  final MessageCallback onMessage;
  const DevicesTab({super.key, required this.api, required this.onMessage});

  @override
  State<DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<DevicesTab> {
  List<ConnectedDevice> _devices = const [];
  List<MacFilterEntry> _blocked = const [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // Load MAC filter first (fast), then DHCP table (can take ~25s on TD-W8961N v5).
      final blocked = await widget.api.fetchMacFilters();
      if (mounted) setState(() => _blocked = blocked);
      final devices = await widget.api.fetchDevices();
      if (mounted) setState(() => _devices = devices);
    } catch (e) {
      widget.onMessage('تعذر جلب الأجهزة: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _block(ConnectedDevice d) async {
    try {
      await widget.api.blockMac(d.mac);
      widget.onMessage('تم حظر ${d.displayName}. اضغط حفظ لتثبيت التغيير.');
      final blocked = await widget.api.fetchMacFilters();
      if (mounted) setState(() => _blocked = blocked);
    } catch (e) {
      widget.onMessage('فشل الحظر: $e', error: true);
    }
  }

  Future<void> _unblock(MacFilterEntry e) async {
    try {
      await widget.api.unblockMacById(e.id);
      widget.onMessage('تم فك الحظر عن ${e.srcMac}.');
      final blocked = await widget.api.fetchMacFilters();
      if (mounted) setState(() => _blocked = blocked);
    } catch (err) {
      widget.onMessage('فشل فك الحظر: $err', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blockedMacs = _blocked.map((e) => e.macNoColons).toSet();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading) ...[
            const LinearProgressIndicator(),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('جارٍ قراءة جدول الأجهزة (قد يستغرق نحو 25 ثانية في هذا المودم)...'),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('الأجهزة المتصلة (${_devices.length})',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
            ],
          ),
          if (_devices.isEmpty && !_loading)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('لا توجد أجهزة ظاهرها الآن. اسحب للتحديث.'))),
          for (final d in _devices)
            Card(
              child: ListTile(
                leading: const Icon(Icons.smartphone_rounded),
                title: Text(d.displayName),
                subtitle: Text('${d.ip} • ${d.mac}\n${d.expiry}', textDirection: TextDirection.ltr),
                isThreeLine: true,
                trailing: blockedMacs.contains(d.macNoColons)
                    ? const Chip(label: Text('محظور'))
                    : TextButton(
                        onPressed: () => _block(d),
                        style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                        child: const Text('حظر'),
                      ),
              ),
            ),
          const SizedBox(height: 16),
          Text('قائمة الحظر (${_blocked.length})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          if (_blocked.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('لا توجد أجهزة محظورة حالياً.'))),
          for (final b in _blocked)
            Card(
              child: ListTile(
                leading: const Icon(Icons.block_rounded),
                title: Text(b.srcMac, textDirection: TextDirection.ltr),
                subtitle: Text('${b.direction} • ${b.action}'),
                trailing: TextButton(
                  onPressed: () => _unblock(b),
                  child: const Text('فك الحظر'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class WifiTab extends StatefulWidget {
  final RouterApi api;
  final MessageCallback onMessage;
  const WifiTab({super.key, required this.api, required this.onMessage});

  @override
  State<WifiTab> createState() => _WifiTabState();
}

class _WifiTabState extends State<WifiTab> {
  WifiSettings? _current;
  bool _enabled = true;
  final _ssidCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ssidCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final w = await widget.api.fetchWifiSettings();
      if (!mounted) return;
      setState(() {
        _current = w;
        _enabled = w.enabled;
        _ssidCtrl.text = w.ssid;
      });
    } catch (e) {
      widget.onMessage('تعذر جلب إعدادات الواي فاي: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveBasic() async {
    final cur = _current;
    if (cur == null) return;
    setState(() => _saving = true);
    try {
      await widget.api.updateWifiBasic(enabled: _enabled, ssid: _ssidCtrl.text.trim(), current: cur);
      widget.onMessage('تم تحديث إعدادات الواي فاي الأساسية.');
    } catch (e) {
      widget.onMessage('فشل التحديث: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePassword() async {
    setState(() => _saving = true);
    try {
      await widget.api.updateWifiPassword(_passCtrl.text);
      _passCtrl.clear();
      widget.onMessage('تم تغيير كلمة سر الواي فاي.');
    } catch (e) {
      widget.onMessage('فشل تغيير كلمة السر: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loading) const LinearProgressIndicator(),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تشغيل الواي فاي'),
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _ssidCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'اسم الشبكة (SSID)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveBasic,
                  icon: const Icon(Icons.wifi_rounded),
                  label: const Text('حفظ الاسم والحالة'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('تغيير كلمة سر الواي فاي',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'كلمة السر الجديدة (8 أحرف فأكثر)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _saving ? null : _savePassword,
                  icon: const Icon(Icons.password_rounded),
                  label: const Text('تطبيق كلمة السر الجديدة'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class LimitsTab extends StatefulWidget {
  final RouterApi api;
  final MessageCallback onMessage;
  const LimitsTab({super.key, required this.api, required this.onMessage});

  @override
  State<LimitsTab> createState() => _LimitsTabState();
}

class _LimitsTabState extends State<LimitsTab> {
  bool _limitEnabled = false;
  final _maxDevicesCtrl = TextEditingController(text: '4');
  final _upCtrl = TextEditingController(text: '0');
  final _downCtrl = TextEditingController(text: '0');
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _maxDevicesCtrl.dispose();
    _upCtrl.dispose();
    _downCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final cl = await widget.api.fetchClientLimit();
      final sp = await widget.api.fetchSpeedLimit();
      if (!mounted) return;
      setState(() {
        _limitEnabled = cl.enabled;
        _maxDevicesCtrl.text = cl.maxDevices.toString();
        _upCtrl.text = sp.upTotalKbps.toString();
        _downCtrl.text = sp.downTotalKbps.toString();
      });
    } catch (e) {
      widget.onMessage('تعذر جلب إعدادات التحكم: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveClientLimit() async {
    setState(() => _saving = true);
    try {
      final maxDev = int.tryParse(_maxDevicesCtrl.text.trim()) ?? 4;
      await widget.api.updateClientLimit(enabled: _limitEnabled, maxDevices: maxDev);
      widget.onMessage('تم حفظ حد عدد الأجهزة.');
    } catch (e) {
      widget.onMessage('فشل الحفظ: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveSpeedLimit() async {
    setState(() => _saving = true);
    try {
      final up = int.tryParse(_upCtrl.text.trim()) ?? 0;
      final down = int.tryParse(_downCtrl.text.trim()) ?? 0;
      await widget.api.updateTotalSpeedLimit(upKbps: up, downKbps: down);
      widget.onMessage('تم حفظ حد السرعة الكلي (kbps).');
    } catch (e) {
      widget.onMessage('فشل الحفظ: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loading) const LinearProgressIndicator(),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('الحد الأقصى لعدد الأجهزة',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تفعيل الحد'),
                  value: _limitEnabled,
                  onChanged: (v) => setState(() => _limitEnabled = v),
                ),
                TextField(
                  controller: _maxDevicesCtrl,
                  enabled: _limitEnabled,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'أقصى عدد أجهزة (1 إلى 32)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveClientLimit,
                  icon: const Icon(Icons.group_outlined),
                  label: const Text('تطبيق حد الأجهزة'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('تحديد السرعة الكلية (Traffic Shaping)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text('القيمة 0 تعني بدون حد (kbps).'),
                const SizedBox(height: 12),
                TextField(
                  controller: _downCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'حد التحميل الكلي (kbps)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _upCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'حد الرفع الكلي (kbps)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _saving ? null : _saveSpeedLimit,
                  icon: const Icon(Icons.speed_rounded),
                  label: const Text('تطبيق حد السرعة'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value, textDirection: TextDirection.ltr, textAlign: TextAlign.left,
                style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  const _MetricTile(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.secondaryContainer.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ],
      ),
    );
  }
}
