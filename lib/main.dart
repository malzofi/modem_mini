import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'router/models.dart';
import 'router/router_api.dart';
import 'services/app_prefs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await AppPrefs.load();
  runApp(ModemMiniApp(prefs: prefs));
}

class ModemMiniApp extends StatelessWidget {
  final AppPrefs prefs;
  const ModemMiniApp({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    // Forced Daylight / Light Theme with high contrast and large readable Arabic text.
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF00796B),
      brightness: Brightness.light,
      surface: const Color(0xFFF6F8F7),
    );

    return MaterialApp(
      title: 'إدارة النت',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF3F6F5),
        cardTheme: CardTheme(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE0E7E5)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF102A26),
          elevation: 0,
          centerTitle: true,
        ),
        textTheme: const TextTheme(
          titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF102A26)),
          titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF102A26)),
          bodyLarge: TextStyle(fontSize: 16, color: Color(0xFF1E3532)),
          bodyMedium: TextStyle(fontSize: 15, color: Color(0xFF3E5652)),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AppLockScreen(prefs: prefs),
    );
  }
}

/// Simple app password screen — completely hides the router IP/admin login UI.
class AppLockScreen extends StatefulWidget {
  final AppPrefs prefs;
  const AppLockScreen({super.key, required this.prefs});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final entered = _passCtrl.text;
    if (entered.trim().isEmpty) {
      setState(() => _error = 'الرجاء إدخال كلمة سر التطبيق');
      return;
    }
    if (!widget.prefs.verifyAppPassword(entered)) {
      setState(() => _error = 'كلمة السر غير صحيحة، حاول مرة أخرى');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final api = RouterApi(host: widget.prefs.routerHost);
    try {
      // Automatically authenticate to the modem in the background.
      final ok = await api.login(widget.prefs.routerUser, widget.prefs.routerPass);
      if (!mounted) return;
      if (!ok) {
        api.dispose();
        setState(() => _error = 'تعذر الدخول التلقائي للمودم. تأكد من الاتصال بالواي فاي.');
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomeScreen(api: api, prefs: widget.prefs)),
      );
    } catch (_) {
      api.dispose();
      if (!mounted) return;
      setState(() => _error = 'تأكد أن الهاتف متصل بواي فاي المنزل ثم حاول مرة أخرى.');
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
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 78,
                        height: 78,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.wifi_lock_rounded, size: 40, color: cs.primary),
                      ),
                      Text(
                        'تطبيق إدارة النت',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'أدخل كلمة سر التطبيق للدخول',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscure,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, letterSpacing: 2),
                        onSubmitted: (_) => _loading ? null : _unlock(),
                        decoration: InputDecoration(
                          labelText: 'كلمة السر',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFA),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      if (widget.prefs.isUsingDefaultPassword) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'كلمة السر الأولى الافتراضية: 1234\nيمكنك تغييرها من الإعدادات بعد الدخول',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: Color(0xFF5D736F)),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: cs.error, fontWeight: FontWeight.w600),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _loading ? null : _unlock,
                        icon: _loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.lock_open_rounded),
                        label: Text(
                          _loading ? 'جارٍ الاتصال بالمودم...' : 'دخول',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

typedef MessageCallback = void Function(String message, {bool error});

class HomeScreen extends StatefulWidget {
  final RouterApi api;
  final AppPrefs prefs;
  const HomeScreen({super.key, required this.api, required this.prefs});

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
        content: Text(msg, style: const TextStyle(fontSize: 15)),
        backgroundColor: error ? const Color(0xFFC62828) : const Color(0xFF00695C),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _lockApp() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => AppLockScreen(prefs: widget.prefs)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      SimpleHomeTab(api: widget.api, onMessage: _snack),
      SimpleDevicesTab(api: widget.api, prefs: widget.prefs, onMessage: _snack),
      SimpleSettingsTab(api: widget.api, prefs: widget.prefs, onMessage: _snack),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة النت', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'قفل التطبيق',
            icon: const Icon(Icons.lock_outline_rounded),
            onPressed: _lockApp,
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.devices_outlined),
            selectedIcon: Icon(Icons.devices_rounded),
            label: 'الأجهزة',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// Tab 1: Simple Home (Zero jargon, friendly status & big buttons)
// ============================================================================

class SimpleHomeTab extends StatefulWidget {
  final RouterApi api;
  final MessageCallback onMessage;
  const SimpleHomeTab({super.key, required this.api, required this.onMessage});

  @override
  State<SimpleHomeTab> createState() => _SimpleHomeTabState();
}

class _SimpleHomeTabState extends State<SimpleHomeTab> {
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
    } catch (_) {
      widget.onMessage('تعذر تحديث حالة الإنترنت، تأكد من الاتصال بالواي فاي', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _humanQuality(AdslStats? adsl) {
    if (adsl == null) return 'غير معروف';
    final snr = double.tryParse(adsl.snrDown) ?? 0;
    if (snr >= 18) return 'ممتازة';
    if (snr >= 12) return 'جيدة';
    if (snr >= 7) return 'متوسطة';
    return 'ضعيفة';
  }

  Color _qualityColor(AdslStats? adsl) {
    if (adsl == null) return Colors.grey;
    final snr = double.tryParse(adsl.snrDown) ?? 0;
    if (snr >= 18) return const Color(0xFF2E7D32);
    if (snr >= 12) return const Color(0xFF00796B);
    if (snr >= 7) return const Color(0xFFEF6C00);
    return const Color(0xFFC62828);
  }

  String _humanSpeed(String raw) {
    final kbps = int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));
    if (kbps == null || kbps == 0) return 'غير متوفر';
    final mbps = kbps / 1000.0;
    return mbps >= 1 ? '${mbps.toStringAsFixed(1)} ميجا' : '$kbps كيلو';
  }

  String _humanUptime(String raw) {
    // Format from router: "days h:m:s" e.g. "0 12:6:59"
    final m = RegExp(r'(\d+)\s+(\d+):(\d+)').firstMatch(raw);
    if (m == null) return raw.isEmpty ? '-' : raw;
    final days = int.tryParse(m.group(1) ?? '0') ?? 0;
    final hrs = int.tryParse(m.group(2) ?? '0') ?? 0;
    final mins = int.tryParse(m.group(3) ?? '0') ?? 0;
    final parts = <String>[];
    if (days > 0) parts.add(days == 1 ? 'يوم' : '$days أيام');
    if (hrs > 0) parts.add(hrs == 1 ? 'ساعة' : '$hrs ساعات');
    if (mins > 0) parts.add('$mins دقيقة');
    return parts.isEmpty ? 'أقل من دقيقة' : parts.join(' و ');
  }

  Future<void> _confirmAndRun({
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function() action,
    required String doneMsg,
    bool danger = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message, style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828)) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await action();
      widget.onMessage(doneMsg);
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) _refresh();
    } catch (_) {
      widget.onMessage('لم تنجح العملية، حاول مرة أخرى', error: true);
    }
  }

  Future<void> _copyRemoteSupportReport() async {
    final st = _status;
    final adsl = _adsl;
    final report = [
      'تقرير حالة المودم (للمساعدة عن بُعد):',
      'الحالة: ${st?.pppoeConnected == true ? "متصل" : "غير متصل"}',
      'المدة: ${_humanUptime(st?.uptime ?? "")}',
      'جودة الخط: ${_humanQuality(adsl)}',
      'السرعة: تحميل ${adsl?.downStream ?? "-"} / رفع ${adsl?.upStream ?? "-"}',
      'الخط (للفني): SNR=${adsl?.snrDown ?? "-"}/${adsl?.snrUp ?? "-"}, Att=${adsl?.attenuationDown ?? "-"}/${adsl?.attenuationUp ?? "-"}, CRC=${adsl?.crcErrors ?? "-"}',
      'WAN IP: ${st?.wanIp ?? "-"}',
    ].join('\n');

    await Clipboard.setData(ClipboardData(text: report));
    widget.onMessage('تم نسخ تقرير الحالة! الصقه الآن في واتساب لإرساله.');
  }

  @override
  Widget build(BuildContext context) {
    final st = _status;
    final adsl = _adsl;
    final online = st?.pppoeConnected == true;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: online ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: online ? const Color(0xFFA5D6A7) : const Color(0xFFEF9A9A)),
            ),
            child: Column(
              children: [
                Icon(
                  online ? Icons.check_circle_rounded : Icons.error_rounded,
                  size: 60,
                  color: online ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                ),
                const SizedBox(height: 10),
                Text(
                  _loading
                      ? 'جارٍ فحص الإنترنت...'
                      : online
                          ? 'الإنترنت شغال بشكل طبيعي'
                          : 'الإنترنت متوقف حالياً',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: online ? const Color(0xFF1B5E20) : const Color(0xFFB71C1C),
                  ),
                ),
                if (!_loading && st != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'يعمل منذ: ${_humanUptime(st.uptime)}',
                    style: const TextStyle(fontSize: 15, color: Color(0xFF2E4743)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _FriendlyRow(
                    icon: Icons.signal_cellular_alt_rounded,
                    label: 'جودة الخط',
                    value: _humanQuality(adsl),
                    valueColor: _qualityColor(adsl),
                  ),
                  const Divider(height: 22),
                  _FriendlyRow(
                    icon: Icons.download_rounded,
                    label: 'سرعة الإنترنت',
                    value: _humanSpeed(adsl?.downStream ?? st?.downstreamSpeed ?? ''),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text('أزرار سريعة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _BigActionButton(
            icon: Icons.sync_rounded,
            label: 'إعادة توصيل الإنترنت',
            subtitle: 'استخدمها إذا كان الإنترنت بطيئاً أو متقطعاً',
            color: const Color(0xFF00796B),
            onPressed: () => _confirmAndRun(
              title: 'إعادة توصيل الإنترنت',
              message: 'سينقطع الإنترنت لبضع ثوانٍ ثم يعود تلقائياً. هل تريد المتابعة؟',
              confirmLabel: 'نعم، أعد التوصيل',
              action: () => widget.api.setPppoeConnection(pppoeNum: st?.pppoeNum ?? '1', connect: !online),
              doneMsg: 'تم إرسال أمر إعادة التوصيل',
            ),
          ),
          const SizedBox(height: 10),
          _BigActionButton(
            icon: Icons.save_rounded,
            label: 'حفظ التغييرات',
            subtitle: 'اضغطها بعد حظر جهاز أو تغيير كلمة السر',
            color: const Color(0xFF1565C0),
            onPressed: () async {
              try {
                await widget.api.saveConfig();
                widget.onMessage('تم حفظ الإعدادات بشكل دائم');
              } catch (_) {
                widget.onMessage('تعذر الحفظ الآن', error: true);
              }
            },
          ),
          const SizedBox(height: 10),
          _BigActionButton(
            icon: Icons.restart_alt_rounded,
            label: 'إعادة تشغيل المودم',
            subtitle: 'يطفئ المودم ويشغله خلال دقيقة واحدة',
            color: const Color(0xFFC62828),
            onPressed: () => _confirmAndRun(
              title: 'إعادة تشغيل المودم',
              message: 'سيتوقف الواي فاي والإنترنت في المنزل لمدة دقيقة تقريباً. هل أنت متأكد؟',
              confirmLabel: 'نعم، أعد التشغيل',
              danger: true,
              action: () => widget.api.reboot(),
              doneMsg: 'جارٍ إعادة تشغيل المودم الآن...',
            ),
          ),
          const SizedBox(height: 10),
          _BigActionButton(
            icon: Icons.support_agent_rounded,
            label: 'نسخ تقرير للمساعدة عن بُعد',
            subtitle: 'ينسخ حالة المودم لترسلها لابنك عبر واتساب',
            color: const Color(0xFF5E35B1),
            onPressed: _copyRemoteSupportReport,
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// Tab 2: Simple Devices (Custom owner names + one-tap Block / Unblock)
// ============================================================================

class SimpleDevicesTab extends StatefulWidget {
  final RouterApi api;
  final AppPrefs prefs;
  final MessageCallback onMessage;
  const SimpleDevicesTab({
    super.key,
    required this.api,
    required this.prefs,
    required this.onMessage,
  });

  @override
  State<SimpleDevicesTab> createState() => _SimpleDevicesTabState();
}

class _SimpleDevicesTabState extends State<SimpleDevicesTab> {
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
      final blocked = await widget.api.fetchMacFilters();
      if (mounted) setState(() => _blocked = blocked);
      final devices = await widget.api.fetchDevices();
      if (mounted) setState(() => _devices = devices);
    } catch (_) {
      widget.onMessage('تعذر جلب الأجهزة، اسحب للأسفل للمحاولة مرة أخرى', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _renameDevice(String mac, String currentLabel) async {
    final ctrl = TextEditingController(text: widget.prefs.getDeviceName(mac) ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسمية الجهاز'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('اكتب اسم صاحب هذا الجهاز (مثلاً: جوال أحمد):', style: TextStyle(fontSize: 15)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: currentLabel,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ الاسم')),
        ],
      ),
    );
    if (saved == true) {
      await widget.prefs.setDeviceName(mac, ctrl.text);
      if (mounted) setState(() {});
      widget.onMessage('تم حفظ اسم الجهاز');
    }
    ctrl.dispose();
  }

  Future<void> _block(ConnectedDevice d) async {
    final label = widget.prefs.getDeviceName(d.mac) ?? d.displayName;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إيقاف النت عن الجهاز'),
        content: Text('هل تريد منع ($label) من استخدام الإنترنت؟', style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، أوقف النت'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.api.blockMac(d.mac);
      widget.onMessage('تم إيقاف النت عن $label. اضغط "حفظ" من الرئيسية لتثبيته.');
      final blocked = await widget.api.fetchMacFilters();
      if (mounted) setState(() => _blocked = blocked);
    } catch (_) {
      widget.onMessage('تعذر إيقاف النت عن الجهاز', error: true);
    }
  }

  Future<void> _unblock(MacFilterEntry e) async {
    final label = widget.prefs.getDeviceName(e.srcMac) ?? 'جهاز غير مُسمّى';
    try {
      await widget.api.unblockMacById(e.id);
      widget.onMessage('تم السماح بالنت لـ $label');
      final blocked = await widget.api.fetchMacFilters();
      if (mounted) setState(() => _blocked = blocked);
    } catch (_) {
      widget.onMessage('تعذر السماح بالنت', error: true);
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
              child: Text('جارٍ البحث عن الأجهزة المتصلة... قد يستغرق حوالي 25 ثانية.'),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('الأجهزة المتصلة الآن (${_devices.length})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              TextButton.icon(
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('تحديث'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_devices.isEmpty && !_loading)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('لا توجد أجهزة ظاهرة حالياً. اضغط تحديث أو اسحب الشاشة للأسفل.'),
              ),
            ),
          for (final d in _devices) ...[
            Builder(builder: (context) {
              final customName = widget.prefs.getDeviceName(d.mac);
              final isBlocked = blockedMacs.contains(d.macNoColons);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: isBlocked ? const Color(0xFFFFEBEE) : const Color(0xFFE0F2F1),
                        child: Icon(
                          isBlocked ? Icons.block_rounded : Icons.smartphone_rounded,
                          color: isBlocked ? const Color(0xFFC62828) : const Color(0xFF00796B),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              customName ?? d.displayName,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                            if (customName == null)
                              const Text(
                                'اضغط القلم لتسميته باسم صاحبه',
                                style: TextStyle(fontSize: 13, color: Color(0xFF607D79)),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'تسمية الجهاز',
                        icon: const Icon(Icons.edit_outlined, color: Color(0xFF00796B)),
                        onPressed: () => _renameDevice(d.mac, d.displayName),
                      ),
                      if (isBlocked)
                        const Chip(
                          label: Text('موقوف', style: TextStyle(color: Color(0xFFC62828), fontWeight: FontWeight.bold)),
                          backgroundColor: Color(0xFFFFEBEE),
                        )
                      else
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFC62828),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          onPressed: () => _block(d),
                          child: const Text('إيقاف النت'),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 18),
          Text('الأجهزة الموقوفة عن النت (${_blocked.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_blocked.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('لا يوجد أي جهاز موقوف حالياً.'),
              ),
            ),
          for (final b in _blocked) ...[
            Builder(builder: (context) {
              final customName = widget.prefs.getDeviceName(b.srcMac);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.block_rounded, color: Color(0xFFC62828)),
                  title: Text(
                    customName ?? 'جهاز غير مُسمّى',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: customName == null ? const Text('اضغط القلم لتسميته باسم صاحبه') : null,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'تسمية',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _renameDevice(b.srcMac, 'جهاز موقوف'),
                      ),
                      FilledButton.tonal(
                        onPressed: () => _unblock(b),
                        child: const Text('السماح بالنت'),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// Tab 3: Simple Settings (Wi-Fi + App Password + Max Devices + Remote Help)
// ============================================================================

class SimpleSettingsTab extends StatefulWidget {
  final RouterApi api;
  final AppPrefs prefs;
  final MessageCallback onMessage;
  const SimpleSettingsTab({
    super.key,
    required this.api,
    required this.prefs,
    required this.onMessage,
  });

  @override
  State<SimpleSettingsTab> createState() => _SimpleSettingsTabState();
}

class _SimpleSettingsTabState extends State<SimpleSettingsTab> {
  WifiSettings? _wifi;
  bool _wifiEnabled = true;
  final _ssidCtrl = TextEditingController();
  final _wifiPassCtrl = TextEditingController();
  bool _obscureWifi = true;

  bool _limitEnabled = false;
  int _maxDevices = 6;

  final _oldAppPassCtrl = TextEditingController();
  final _newAppPassCtrl = TextEditingController();
  final _confirmAppPassCtrl = TextEditingController();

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
    _wifiPassCtrl.dispose();
    _oldAppPassCtrl.dispose();
    _newAppPassCtrl.dispose();
    _confirmAppPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final w = await widget.api.fetchWifiSettings();
      final cl = await widget.api.fetchClientLimit();
      if (!mounted) return;
      setState(() {
        _wifi = w;
        _wifiEnabled = w.enabled;
        _ssidCtrl.text = w.ssid;
        _limitEnabled = cl.enabled;
        _maxDevices = cl.maxDevices.clamp(1, 32);
      });
    } catch (_) {
      widget.onMessage('تعذر تحميل الإعدادات', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveWifiBasic() async {
    final cur = _wifi;
    if (cur == null) return;
    setState(() => _saving = true);
    try {
      await widget.api.updateWifiBasic(enabled: _wifiEnabled, ssid: _ssidCtrl.text.trim(), current: cur);
      await widget.api.saveConfig();
      widget.onMessage('تم حفظ إعدادات الواي فاي بنجاح');
    } catch (_) {
      widget.onMessage('تعذر حفظ إعدادات الواي فاي', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveWifiPass() async {
    if (_wifiPassCtrl.text.length < 8) {
      widget.onMessage('كلمة سر الواي فاي يجب أن تكون 8 أحرف أو أكثر', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.api.updateWifiPassword(_wifiPassCtrl.text);
      await widget.api.saveConfig();
      _wifiPassCtrl.clear();
      widget.onMessage('تم تغيير كلمة سر الواي فاي وحفظها');
    } catch (_) {
      widget.onMessage('تعذر تغيير كلمة سر الواي فاي', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveMaxDevices() async {
    setState(() => _saving = true);
    try {
      await widget.api.updateClientLimit(enabled: _limitEnabled, maxDevices: _maxDevices);
      await widget.api.saveConfig();
      widget.onMessage('تم حفظ الحد الأقصى لعدد الأجهزة');
    } catch (_) {
      widget.onMessage('تعذر حفظ حد الأجهزة', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changeAppPassword() async {
    if (!widget.prefs.verifyAppPassword(_oldAppPassCtrl.text)) {
      widget.onMessage('كلمة السر الحالية للتطبيق غير صحيحة', error: true);
      return;
    }
    final np = _newAppPassCtrl.text.trim();
    if (np.length < 4) {
      widget.onMessage('كلمة السر الجديدة يجب أن تكون 4 أحرف/أرقام على الأقل', error: true);
      return;
    }
    if (np != _confirmAppPassCtrl.text.trim()) {
      widget.onMessage('كلمتا السر غير متطابقتين', error: true);
      return;
    }
    await widget.prefs.setAppPassword(np);
    _oldAppPassCtrl.clear();
    _newAppPassCtrl.clear();
    _confirmAppPassCtrl.clear();
    widget.onMessage('تم تغيير كلمة سر التطبيق بنجاح');
  }

  Future<void> _showAdvancedDialog() async {
    final hostCtrl = TextEditingController(text: widget.prefs.routerHost);
    final userCtrl = TextEditingController(text: widget.prefs.routerUser);
    final passCtrl = TextEditingController(text: widget.prefs.routerPass);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعدادات متقدمة (للمساعدة عن بُعد)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'ملاحظة مهمة للمساعدة أثناء السفر:\n'
                'لأن شركة الإنترنت تعطي عنوان IP داخلي، فتح البورتات في المودم لن يعمل.\n'
                'للمساعدة عن بُعد استخدم برنامج RustDesk أو AnyDesk على هاتف والدك، أو ربط VPN مثل Tailscale.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hostCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'عنوان المودم', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: userCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'اسم دخول المودم', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: passCtrl,
                textDirection: TextDirection.ltr,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'كلمة سر المودم', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إغلاق')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (saved == true) {
      await widget.prefs.setRouterConnection(
        host: hostCtrl.text,
        user: userCtrl.text,
        pass: passCtrl.text,
      );
      widget.api.host = widget.prefs.routerHost;
      widget.onMessage('تم تحديث إعدادات الاتصال بالمودم');
    }
    hostCtrl.dispose();
    userCtrl.dispose();
    passCtrl.dispose();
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
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الواي فاي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_wifiEnabled ? 'الواي فاي شغال' : 'الواي فاي مطفأ',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  value: _wifiEnabled,
                  onChanged: (v) => setState(() => _wifiEnabled = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _ssidCtrl,
                  decoration: InputDecoration(
                    labelText: 'اسم شبكة الواي فاي',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveWifiBasic,
                  icon: const Icon(Icons.wifi_rounded),
                  label: const Text('حفظ اسم وحالة الواي فاي', style: TextStyle(fontSize: 16)),
                ),
                const Divider(height: 28),
                TextField(
                  controller: _wifiPassCtrl,
                  obscureText: _obscureWifi,
                  decoration: InputDecoration(
                    labelText: 'كلمة سر الواي فاي الجديدة (8 أحرف فأكثر)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureWifi ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscureWifi = !_obscureWifi),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _saving ? null : _saveWifiPass,
                  icon: const Icon(Icons.password_rounded),
                  label: const Text('تغيير كلمة سر الواي فاي', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('كلمة سر التطبيق', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextField(
                  controller: _oldAppPassCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'كلمة السر الحالية',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _newAppPassCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'كلمة السر الجديدة',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _confirmAppPassCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'تأكيد كلمة السر الجديدة',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _changeAppPassword,
                  icon: const Icon(Icons.lock_reset_rounded),
                  label: const Text('تغيير كلمة سر التطبيق', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الحد الأقصى لعدد الأجهزة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تحديد عدد الأجهزة المسموح بها'),
                  value: _limitEnabled,
                  onChanged: (v) => setState(() => _limitEnabled = v),
                ),
                if (_limitEnabled) ...[
                  Text('العدد المسموح: $_maxDevices أجهزة',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Slider(
                    value: _maxDevices.toDouble(),
                    min: 1,
                    max: 20,
                    divisions: 19,
                    label: '$_maxDevices',
                    onChanged: (v) => setState(() => _maxDevices = v.round()),
                  ),
                ],
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: _saving ? null : _saveMaxDevices,
                  icon: const Icon(Icons.group_outlined),
                  label: const Text('حفظ عدد الأجهزة', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            onPressed: _showAdvancedDialog,
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text('إعدادات متقدمة (للمساعدة عن بُعد)'),
          ),
        ),
      ],
    );
  }
}

class _FriendlyRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  const _FriendlyRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 16)),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: valueColor ?? const Color(0xFF102A26),
          ),
        ),
      ],
    );
  }
}

class _BigActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onPressed;
  const _BigActionButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE0E7E5)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: color.withOpacity(0.12),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0xFF5D736F))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded, color: Color(0xFF90A4AE)),
            ],
          ),
        ),
      ),
    );
  }
}
