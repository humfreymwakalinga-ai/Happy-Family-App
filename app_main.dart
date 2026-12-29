import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String baseUrl = 'https://happy-family-app.onrender.com';
const String logoAsset = 'logo.png';

final ValueNotifier<Color> themeColorNotifier = ValueNotifier(const Color(0xFF1B5E20));
final ValueNotifier<int> wallpaperIndexNotifier = ValueNotifier(0);
final ValueNotifier<String?> customWallpaperPathNotifier = ValueNotifier(null);
final ValueNotifier<String?> profilePhotoNotifier = ValueNotifier(null);

final ValueNotifier<Map<String, String>> paymentAccountsNotifier = ValueNotifier({
  'M-Pesa': 'Haijawekwa',
  'HaloPesa': 'Haijawekwa',
  'Airtel Money': 'Haijawekwa',
});

final List<BoxDecoration> appWallpapers = [
  const BoxDecoration(color: Color(0xFFF4F7F5)),
  const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
  const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFE3F2FD), Color(0xFFBBDEFB)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
  const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFF8E1), Color(0xFFFFECB3)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
  const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFF3E5F5), Color(0xFFE1BEE7)], begin: Alignment.topRight, end: Alignment.bottomLeft)),
  const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF263238), Color(0xFF37474F)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
];

final List<String> wallpaperNames = ['Kawaida', 'Kijani Laini', 'Bluu ya Anga', 'Dhahabu', 'Zambarau', 'Giza'];

Future<void> loadSavedPrefs() async {
  final prefs = await SharedPreferences.getInstance();
  wallpaperIndexNotifier.value = prefs.getInt('wp_index') ?? 0;
  customWallpaperPathNotifier.value = prefs.getString('wp_custom_path');
  profilePhotoNotifier.value = prefs.getString('profile_photo');
  final colorVal = prefs.getInt('theme_color');
  if (colorVal != null) themeColorNotifier.value = Color(colorVal);
  final rawAccounts = prefs.getString('payment_accounts');
  if (rawAccounts != null) {
    final decoded = Map<String, dynamic>.from(jsonDecode(rawAccounts));
    paymentAccountsNotifier.value = {
      'M-Pesa': '${decoded['M-Pesa'] ?? 'Haijawekwa'}',
      'HaloPesa': '${decoded['HaloPesa'] ?? 'Haijawekwa'}',
      'Airtel Money': '${decoded['Airtel Money'] ?? 'Haijawekwa'}',
    };
  }
}

Future<void> savePrefs() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt('wp_index', wallpaperIndexNotifier.value);
  if (customWallpaperPathNotifier.value != null) {
    await prefs.setString('wp_custom_path', customWallpaperPathNotifier.value!);
  } else {
    await prefs.remove('wp_custom_path');
  }
  if (profilePhotoNotifier.value != null) {
    await prefs.setString('profile_photo', profilePhotoNotifier.value!);
  }
  await prefs.setInt('theme_color', themeColorNotifier.value.value);
  await prefs.setString('payment_accounts', jsonEncode(paymentAccountsNotifier.value));
}

BoxDecoration currentBackgroundDecoration(int wpIndex, String? customPath) {
  if (customPath != null && File(customPath).existsSync()) {
    return BoxDecoration(
      image: DecorationImage(
        image: FileImage(File(customPath)),
        fit: BoxFit.cover,
        colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.25), BlendMode.darken),
      ),
    );
  }
  return appWallpapers[wpIndex % appWallpapers.length];
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadSavedPrefs();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Color>(
      valueListenable: themeColorNotifier,
      builder: (_, color, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Happy Family Vicoba',
        theme: ThemeData(
          colorSchemeSeed: color,
          useMaterial3: true,
          cardTheme: CardThemeData(
            elevation: 2,
            color: Colors.white.withOpacity(0.94),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        home: const SplashPage(),
      ),
    );
  }
}

Future<dynamic> api(String method, String path, [Map? body, String? token]) async {
  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 90);
  final uri = Uri.parse('$baseUrl$path');
  final req = method == 'GET' ? await client.getUrl(uri) : await client.postUrl(uri);
  req.headers.contentType = ContentType.json;
  if (token != null && token.isNotEmpty) req.headers.set('x-token', 'Bearer $token');
  if (body != null) req.write(jsonEncode(body));
  final res = await req.close();
  final text = await res.transform(utf8.decoder).join();
  client.close();
  dynamic data;
  try {
    data = text.isEmpty ? {} : jsonDecode(text);
  } catch (_) {
    throw Exception(text.isEmpty ? 'Server imerudisha ${res.statusCode}' : text);
  }
  if (res.statusCode >= 400) {
    throw Exception(data is Map ? (data['detail'] ?? text) : text);
  }
  return data;
}

Future<void> doLogin(BuildContext context, String phone, String pin) async {
  final data = await api('POST', '/login', {'phone': phone, 'pin': pin});
  if (!context.mounted) return;
  Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => HomePage(data: Map<String, dynamic>.from(data))),
      (_) => false);
}

Widget field(TextEditingController c, String label,
        {bool obscure = false, TextInputType? type, IconData? icon}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon != null ? Icon(icon) : null,
          filled: true,
          fillColor: Colors.white.withOpacity(0.92),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final phone = TextEditingController();
  final pin = TextEditingController();
  bool loading = false;
  String error = '';

  Future<void> login() async {
    setState(() { loading = true; error = ''; });
    try {
      await doLogin(context, phone.text.trim(), pin.text.trim());
    } catch (e) {
      if (mounted) setState(() => error = 'Imeshindikana: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF1B5E20), Color(0xFF4CAF50)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Card(
                color: Colors.white.withOpacity(0.96),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Image.asset(logoAsset, width: 220),
                    const SizedBox(height: 8),
                    const Text('Happy Family', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                    const Text('Vicoba • M-Pesa • HaloPesa • Airtel Money', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    const SizedBox(height: 24),
                    field(phone, 'Namba ya simu', type: TextInputType.phone, icon: Icons.phone),
                    field(pin, 'PIN au password', obscure: true, icon: Icons.lock),
                    if (error.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(bottom: 16),
                          child: Text(error, style: const TextStyle(color: Colors.red))),
                    SizedBox(width: double.infinity, height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                          onPressed: loading ? null : login,
                          child: Text(loading ? 'Inaingia, subiri...' : 'Ingia', style: const TextStyle(fontSize: 16)),
                        )),
                    TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPinPage())),
                      child: const Text('Umesahau PIN?'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterPage())),
                      child: const Text('Huna akaunti? Tengeneza kikundi kipya'),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final group = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final pin = TextEditingController();
  final confirm = TextEditingController();
  final goal = TextEditingController();
  bool loading = false;
  String error = '';

  Future<void> register() async {
    if (group.text.trim().isEmpty || name.text.trim().isEmpty ||
        phone.text.trim().isEmpty || pin.text.trim().length < 4) {
      setState(() => error = 'Jaza kila kitu, PIN iwe herufi 4 au zaidi');
      return;
    }
    if (pin.text.trim() != confirm.text.trim()) {
      setState(() => error = 'PIN hazifanani, jaribu tena');
      return;
    }
    setState(() { loading = true; error = ''; });
    try {
      await api('POST', '/groups', {
        'full_name': group.text.trim(),
        'group_name': group.text.trim(),
        'admin_name': name.text.trim(),
        'full_name': name.text.trim(),
        'phone': phone.text.trim(),
        'admin_phone': phone.text.trim(),
        'email': email.text.trim(),
        'admin_email': email.text.trim(),
        'goal_amount': double.tryParse(goal.text.trim()) ?? 0,
        'pin': pin.text.trim(),
        'admin_pin': pin.text.trim(),
      });
      if (!mounted) return;
      await doLogin(context, phone.text.trim(), pin.text.trim());
    } catch (e) {
      if (mounted) setState(() => error = 'Imeshindikana: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tengeneza Kikundi / Akaunti')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Image.asset(logoAsset, width: 180),
            const SizedBox(height: 12),
            field(group, 'Jina la kikundi (mfano: Familia ya Juma)', icon: Icons.groups),
            field(goal, 'Lengo la kikundi (TSh)', type: TextInputType.number, icon: Icons.flag),
            field(name, 'Jina lako kamili', icon: Icons.person),
            field(phone, 'Namba yako ya simu', type: TextInputType.phone, icon: Icons.phone),
            field(email, 'Email yako (si lazima)', icon: Icons.email_outlined, type: TextInputType.emailAddress),
            field(pin, 'Tengeneza PIN au password', obscure: true, icon: Icons.lock),
            field(confirm, 'Rudia PIN au password', obscure: true, icon: Icons.lock_outline),
            if (error.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 16),
                  child: Text(error, style: const TextStyle(color: Colors.red))),
            SizedBox(width: double.infinity, height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: loading ? null : register,
                  child: Text(loading ? 'Inatengeneza, subiri...' : 'Tengeneza akaunti'),
                )),
          ]),
        ),
      );
}

class ForgotPinPage extends StatefulWidget {
  const ForgotPinPage({super.key});
  @override
  State<ForgotPinPage> createState() => _ForgotPinPageState();
}

class _ForgotPinPageState extends State<ForgotPinPage> {
  final phone = TextEditingController();
  final code = TextEditingController();
  final newPin = TextEditingController();
  final confirm = TextEditingController();
  bool loading = false;
  bool codeSent = false;
  String? error;
  String? message;

  Future<void> sendCode() async {
    setState(() { loading = true; error = null; });
    try {
      await api('POST', '/forgot-pin', {'phone': phone.text.trim()});
      setState(() { codeSent = true; message = 'Msimbo umetumwa kwenye ${phone.text.trim()}'; });
    } catch (e) {
      setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> resetPin() async {
    if (newPin.text != confirm.text) {
      setState(() => error = 'PIN hazifanani');
      return;
    }
    setState(() { loading = true; error = null; });
    try {
      await api('POST', '/reset-pin', {
        'phone': phone.text.trim(),
        'code': code.text.trim(),
        'pin': newPin.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN imebadilishwa, ingia sasa')));
      Navigator.pop(context);
    } catch (e) {
      setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Umesahau PIN')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            field(phone, 'Namba ya simu uliyojiandikisha', type: TextInputType.phone, icon: Icons.phone),
            if (codeSent) ...[
              field(code, 'Msimbo uliotumwa kwa SMS', type: TextInputType.number, icon: Icons.sms),
              field(newPin, 'PIN mpya', obscure: true, icon: Icons.lock),
              field(confirm, 'Rudia PIN mpya', obscure: true, icon: Icons.lock_outline),
            ],
            if (message != null)
              Padding(padding: const EdgeInsets.only(bottom: 12),
                  child: Text(message!, style: const TextStyle(color: Colors.green))),
            if (error != null)
              Padding(padding: const EdgeInsets.only(bottom: 12),
                  child: Text(error!, style: const TextStyle(color: Colors.red))),
            SizedBox(width: double.infinity, height: 50,
                child: FilledButton(
                  onPressed: loading ? null : (codeSent ? resetPin : sendCode),
                  child: Text(loading ? 'Subiri...' : codeSent ? 'Badilisha PIN' : 'Nitume msimbo'),
                )),
          ]),
        ),
      );
}
class HomePage extends StatefulWidget {
  final Map<String, dynamic> data;
  const HomePage({super.key, required this.data});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? dash;
  String error = '';
  int _tabIndex = 0;
  bool _hidePersonalBalance = true;
  String _search = '';

  String get token => (widget.data['token'] ?? widget.data['access_token'] ?? '').toString();

  Map<String, dynamic> get currentMember {
    final m = widget.data['member'];
    return m is Map ? Map<String, dynamic>.from(m) : <String, dynamic>{};
  }

  dynamic get groupId {
    if (widget.data['group_id'] != null) return widget.data['group_id'];
    if (currentMember['group_id'] != null) return currentMember['group_id'];
    final g = widget.data['group'];
    if (g is Map) return g['id'];
    return null;
  }

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      if (groupId == null) throw Exception('group_id haikupatikana');
      final d = await api('GET', '/groups/$groupId/dashboard', null, token);
      if (mounted) setState(() { dash = Map<String, dynamic>.from(d); error = ''; });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  void msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> pickProfilePhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;
    profilePhotoNotifier.value = picked.path;
    await savePrefs();
    msg('Picha ya profile imewekwa');
  }

  Future<void> openContributionDialog() async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String provider = 'M-Pesa';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Ongeza Mchango'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: provider,
              decoration: const InputDecoration(labelText: 'Akaunti ya Malipo', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'M-Pesa', child: Text('M-Pesa')),
                DropdownMenuItem(value: 'HaloPesa', child: Text('HaloPesa')),
                DropdownMenuItem(value: 'Airtel Money', child: Text('Airtel Money')),
              ],
              onChanged: (v) => setLocal(() => provider = v ?? 'M-Pesa'),
            ),
            const SizedBox(height: 12),
            TextField(controller: amountCtrl, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Kiasi (TSh)', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Kumbukumbu', border: OutlineInputBorder())),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hifadhi')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final note = noteCtrl.text.trim();
      await api('POST', '/contributions', {
        'member_id': currentMember['id'],
        'group_id': groupId,
        'amount': num.tryParse(amountCtrl.text.trim()) ?? 0,
        'payment_method': provider,
        'provider': provider,
        'note': '$provider${note.isNotEmpty ? ' - $note' : ''}',
        'description': '$provider${note.isNotEmpty ? ' - $note' : ''}',
      }, token);
      msg('Mchango wa $provider umehifadhiwa');
      load();
    } catch (e) { msg('Hitilafu: $e'); }
  }

  Future<void> form(String title, List<String> fields, String path,
      Map<String, dynamic> Function(Map<String, String>) build) async {
    final ctrls = {for (var f in fields) f: TextEditingController()};
    final labels = {'full_name': 'Jina kamili', 'phone': 'Namba ya simu', 'pin': 'PIN',
      'role': 'Nafasi (member/admin)', 'title': 'Kichwa', 'amount': 'Kiasi (TSh)',
      'description': 'Maelezo'};
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var f in fields)
            Padding(padding: const EdgeInsets.only(bottom: 12),
              child: TextField(controller: ctrls[f],
                obscureText: f == 'pin',
                keyboardType: (f == 'amount' || f == 'phone') ? TextInputType.number : TextInputType.text,
                decoration: InputDecoration(labelText: labels[f] ?? f, border: const OutlineInputBorder()))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hifadhi')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api('POST', path, build({for (var e in ctrls.entries) e.key: e.value.text.trim()}), token);
      msg('Imehifadhiwa');
      load();
    } catch (e) { msg('Hitilafu: $e'); }
  }

  Future<void> decide(String kind, dynamic id, bool approve) async {
    try {
      await api('POST', '/$kind/$id/${approve ? 'approve' : 'reject'}', {}, token);
      msg(approve ? 'Imeidhinishwa' : 'Imekataliwa');
      load();
    } catch (e) { msg('Hitilafu: $e'); }
  }

  String fmt(dynamic v) {
    if (v is Map) {
      return v.entries.where((e) => e.value is! Map && e.value is! List && e.key != 'id')
          .map((e) => '${e.key}: ${e.value}').join('\n');
    }
    return '$v';
  }

  String _findBalance(String keyword) {
    if (dash == null) return '0';
    for (var e in dash!.entries) {
      if (e.key.toLowerCase().contains(keyword) && e.value is num) return '${e.value}';
      if (e.value is Map) {
        for (var sub in (e.value as Map).entries) {
          if (sub.key.toString().toLowerCase().contains(keyword) && sub.value is num) return '${sub.value}';
        }
      }
    }
    return '0';
  }

  String _findMyPersonalBalance() {
    if (dash == null) return '0';
    for (final key in ['my_balance', 'member_balance', 'personal_balance']) {
      if (dash![key] is num) return '${dash![key]}';
    }
    final myId = currentMember['id']?.toString();
    final myPhone = currentMember['phone']?.toString();
    for (var e in dash!.entries) {
      if (e.value is List) {
        for (var item in (e.value as List)) {
          if (item is Map) {
            final match = (myId != null && '${item['id'] ?? item['member_id']}' == myId) ||
                (myPhone != null && '${item['phone']}' == myPhone);
            if (match) {
              for (final k in ['balance', 'personal_balance', 'total_contribution', 'contributed']) {
                if (item[k] is num) return '${item[k]}';
              }
            }
          }
        }
      }
    }
    return '0';
  }

  Widget _actionButton(IconData icon, String label, Color color, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: color, size: 28)),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );

  List<Widget> section(String key, dynamic value) {
    final titles = {'group': 'KIKUNDI', 'summary': 'MUHTASARI', 'my_account': 'AKAUNTI YANGU',
      'members': 'WANACHAMA', 'contributions': 'MICHANGO', 'expenses': 'MATUMIZI',
      'recent_contributions': 'MICHANGO YA HIVI KARIBUNI', 'recent_expenses': 'MATUMIZI YA HIVI KARIBUNI'};
    if (value is List) {
      final kind = key.contains('expense') ? 'expenses' : 'contributions';
      final items = _search.isEmpty ? value
          : value.where((i) => fmt(i).toLowerCase().contains(_search.toLowerCase())).toList();
      return [
        Padding(padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text('${titles[key] ?? key.toUpperCase()} (${items.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
        if (items.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Hakuna taarifa bado'))),
        for (var item in items)
          Card(child: ListTile(
            leading: CircleAvatar(
              backgroundColor: kind == 'expenses' ? Colors.red.shade50 : Colors.green.shade50,
              child: Icon(key.contains('member') ? Icons.person
                  : kind == 'expenses' ? Icons.arrow_upward : Icons.arrow_downward,
                  color: kind == 'expenses' ? Colors.red : Colors.green),
            ),
            title: Text(item is Map ? '${item['name'] ?? item['title'] ?? item['amount'] ?? ''}' : '$item',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(fmt(item)),
            trailing: (item is Map && item['id'] != null &&
                    '${item['status'] ?? ''}'.toLowerCase().contains('pending'))
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.check_circle, color: Colors.green),
                        onPressed: () => decide(kind, item['id'], true)),
                    IconButton(icon: const Icon(Icons.cancel, color: Colors.red),
                        onPressed: () => decide(kind, item['id'], false)),
                  ])
                : null,
          )),
      ];
    }
    if (value is Map) {
      final labels = {'name': 'Jina', 'goal_amount': 'Lengo', 'status': 'Hali', 'balance': 'Salio',
        'total_contributions': 'Jumla ya michango', 'total_expenses': 'Jumla ya matumizi',
        'total_members': 'Idadi ya wanachama', 'role': 'Nafasi yangu', 'phone': 'Simu',
        'email': 'Barua pepe', 'amount': 'Kiasi', 'contributed': 'Nilichochanga',
        'pending_amount': 'Inayosubiri'};
      final rows = value.entries.where((e) => e.key != 'id' &&
          !'${e.key}'.endsWith('_id') && e.value != null && '${e.value}'.isNotEmpty &&
          e.value is! Map && e.value is! List).toList();
      if (rows.isEmpty) return [];
      return [
        Padding(padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text(titles[key] ?? key.toUpperCase(),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
        Card(child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            ListTile(
              title: Text(labels[rows[i].key] ?? '${rows[i].key}'),
              trailing: Text(rows[i].value is num ? 'TSh ${rows[i].value}' : '${rows[i].value}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            if (i < rows.length - 1) const Divider(height: 1),
          ],
        ])),
      ];
    }
    return [];
  }

  Widget _buildDashboard(Color primaryColor) {
    final name = (currentMember['name'] ?? 'Mwanachama').toString();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [primaryColor, primaryColor.withOpacity(0.78)],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Habari, $name', style: const TextStyle(color: Colors.white70, fontSize: 15)),
            const Icon(Icons.account_balance_wallet, color: Colors.white, size: 28),
          ]),
          const SizedBox(height: 10),
          const Text('SALIO LA KIKUNDI (TZS)', style: TextStyle(color: Colors.white70, fontSize: 11)),
          Text('TZS ${_findBalance('balance')}',
              style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Michango Yote', style: TextStyle(color: Colors.white70, fontSize: 12)),
              Text('+${_findBalance('contribution')}',
                  style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 15)),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('Matumizi Yote', style: TextStyle(color: Colors.white70, fontSize: 12)),
              Text('-${_findBalance('expense')}',
                  style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 15)),
            ]),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      Card(child: ListTile(
        leading: CircleAvatar(backgroundColor: primaryColor.withOpacity(0.15),
            child: Icon(Icons.lock_person, color: primaryColor)),
        title: const Text('Salio Lako Binafsi (Siri)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(_hidePersonalBalance ? '••••••' : 'TZS ${_findMyPersonalBalance()}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        trailing: IconButton(
          icon: Icon(_hidePersonalBalance ? Icons.visibility : Icons.visibility_off),
          onPressed: () => setState(() => _hidePersonalBalance = !_hidePersonalBalance),
        ),
      )),
      const SizedBox(height: 12),
      ValueListenableBuilder<Map<String, String>>(
        valueListenable: paymentAccountsNotifier,
        builder: (_, accounts, __) => Card(child: Padding(padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('AKAUNTI ZA MALIPO YA KIKUNDI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: accounts.entries.map((e) => Chip(
              avatar: const Icon(Icons.phone_android, size: 16),
              label: Text('${e.key}: ${e.value}'),
            )).toList()),
          ]))),
      ),
      const SizedBox(height: 14),
      Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _actionButton(Icons.person_add, 'Mwanachama', Colors.blue, () {
            form('Ongeza mwanachama', ['name', 'phone', 'pin', 'role'], '/members',
                (v) => {...v, 'group_id': groupId, 'role': v['role']!.isEmpty ? 'member' : v['role']});
          }),
          _actionButton(Icons.payments, 'Mchango', Colors.green, openContributionDialog),
          _actionButton(Icons.shopping_cart, 'Matumizi', Colors.orange, () {
            form('Ongeza matumizi', ['title', 'amount', 'description'], '/expenses', (v) => {
                  'group_id': groupId, 'title': v['title'],
                  'amount': num.tryParse(v['amount']!) ?? 0,
                  'description': v['description'], 'category': v['title'],
                });
          }),
          _actionButton(Icons.event, 'Event', Colors.purple, () => setState(() => _tabIndex = 2)),
        ]))),
      for (var e in dash!.entries) ...section(e.key, e.value),
    ]);
  }

    @override
  Widget build(BuildContext context) {
    final titles = ['Happy Family', 'Miamala Yote', 'Event', 'Chat', 'Settings'];
    return ValueListenableBuilder<String?>(
      valueListenable: customWallpaperPathNotifier,
      builder: (_, customPath, __) => ValueListenableBuilder<int>(
        valueListenable: wallpaperIndexNotifier,
        builder: (_, wpIndex, __) => ValueListenableBuilder<Color>(
          valueListenable: themeColorNotifier,
          builder: (_, primaryColor, __) => Scaffold(
            appBar: AppBar(
              title: Text(titles[_tabIndex]),
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              leading: InkWell(
                onTap: () => setState(() => _tabIndex = 4),
                child: ValueListenableBuilder<String?>(
                  valueListenable: profilePhotoNotifier,
                  builder: (_, path, __) => CircleAvatar(
                    backgroundColor: Colors.white24,
                    backgroundImage: (path != null && File(path).existsSync()) ? FileImage(File(path)) : null,
                    child: (path == null || !File(path).existsSync())
                        ? const Icon(Icons.account_circle, size: 32, color: Colors.white) : null,
                  ),
                ),
              ),
              actions: [
                IconButton(icon: const Icon(Icons.camera_alt), onPressed: pickProfilePhoto),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (v) {
                    if (v == 'setting') setState(() => _tabIndex = 4);
                    if (v == 'event') setState(() => _tabIndex = 2);
                    if (v == 'chat') setState(() => _tabIndex = 3);
                    if (v == 'zaidi') {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => ZaidiPage(
                          token: token, groupId: groupId,
                          myName: (currentMember['name'] ?? 'Mimi').toString())));
                    }
                    if (v == 'newgroup') {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterPage()));
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'setting', child: Text('⚙️ Setting')),
                    PopupMenuItem(value: 'newgroup', child: Text('➕ New Group')),
                    PopupMenuItem(value: 'event', child: Text('📅 Event')),
                    PopupMenuItem(value: 'chat', child: Text('💬 Chat')),
                    PopupMenuItem(value: 'zaidi', child: Text('📂 Zaidi (Mikopo, Faini, Hisa)')),
                  ],
                ),
                IconButton(icon: const Icon(Icons.refresh), onPressed: load),
              ],
              bottom: _tabIndex <= 1
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(64),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          decoration: InputDecoration(
                            hintText: 'Tafuta mwanachama au muamala',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
            body: Container(
              decoration: currentBackgroundDecoration(wpIndex, customPath),
              child: _tabIndex == 4
                  ? SettingsPage(userData: widget.data)
                  : _tabIndex == 2
                      ? EventPage(token: token, groupId: groupId)
                      : _tabIndex == 3
                          ? ChatPage(token: token, groupId: groupId,
                              myName: (currentMember['name'] ?? 'Mimi').toString())
                          : error.isNotEmpty
                              ? Center(child: Card(child: Padding(padding: const EdgeInsets.all(20),
                                  child: Text('Hitilafu: $error'))))
                              : dash == null
                                  ? const Center(child: CircularProgressIndicator())
                                  : _tabIndex == 0
                                      ? _buildDashboard(primaryColor)
                                      : ListView(padding: const EdgeInsets.all(16), children: [
                                          for (var e in dash!.entries)
                                            if (e.value is List) ...section(e.key, e.value),
                                        ]),
            ),
            bottomNavigationBar: BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              currentIndex: _tabIndex,
              selectedItemColor: primaryColor,
              onTap: (i) => setState(() => _tabIndex = i),
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Nyumbani'),
                BottomNavigationBarItem(icon: Icon(Icons.receipt_long), label: 'Miamala'),
                BottomNavigationBarItem(icon: Icon(Icons.event), label: 'Event'),
                BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'Chat'),
                BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
        class EventPage extends StatefulWidget {
  final String token;
  final dynamic groupId;
  const EventPage({super.key, required this.token, required this.groupId});
  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  List<Map<String, dynamic>> events = [];
  String filter = 'Zote';
  bool loading = true;

  final categories = const [
    {'name': 'Sherehe', 'emoji': '🎉', 'color': Colors.pink},
    {'name': 'Msiba', 'emoji': '🕊️', 'color': Colors.blueGrey},
    {'name': 'Nyingine', 'emoji': '📌', 'color': Colors.teal},
  ];

  @override
  void initState() { super.initState(); loadEvents(); }

  Future<void> loadEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final local = prefs.getStringList('events_${widget.groupId}') ?? [];
    var list = local.map((s) => Map<String, dynamic>.from(jsonDecode(s))).toList();
    try {
      final d = await api('GET', '/groups/${widget.groupId}/events', null, widget.token);
      final serverList = d is List ? d : (d is Map ? (d['events'] ?? []) : []);
      if (serverList is List && serverList.isNotEmpty) {
        list = serverList.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    if (mounted) setState(() { events = list.reversed.toList(); loading = false; });
  }

  Future<void> saveLocal(Map<String, dynamic> event) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'events_${widget.groupId}';
    final local = prefs.getStringList(key) ?? [];
    local.add(jsonEncode(event));
    await prefs.setStringList(key, local);
  }

  Future<void> addEvent(String category) async {
    final title = TextEditingController();
    final person = TextEditingController();
    final date = TextEditingController();
    final place = TextEditingController();
    final amount = TextEditingController();
    final note = TextEditingController();

    final labels = category == 'Sherehe'
        ? ['Jina la sherehe (mfano: Harusi)', 'Mhusika ni nani', 'Tarehe (mfano: 20/12/2026)', 'Mahali', 'Kiasi kinachohitajika (TSh)', 'Maelezo']
        : category == 'Msiba'
            ? ['Msiba wa nani', 'Uhusiano na kikundi', 'Tarehe ya mazishi', 'Mahali pa mazishi', 'Kiasi cha rambirambi (TSh)', 'Maelezo']
            : ['Kichwa cha tukio', 'Mhusika ni nani', 'Tarehe', 'Mahali', 'Kiasi (TSh)', 'Maelezo'];
    final ctrls = [title, person, date, place, amount, note];

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Ongeza $category'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            Padding(padding: const EdgeInsets.only(bottom: 12),
              child: TextField(controller: ctrls[i],
                keyboardType: i == 4 ? TextInputType.number : TextInputType.text,
                decoration: InputDecoration(labelText: labels[i], border: const OutlineInputBorder()))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hifadhi')),
        ],
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;

    final event = {
      'category': category,
      'title': title.text.trim(),
      'person': person.text.trim(),
      'date': date.text.trim(),
      'place': place.text.trim(),
      'amount': num.tryParse(amount.text.trim()) ?? 0,
      'note': note.text.trim(),
      'group_id': widget.groupId,
    };
    try {
      await api('POST', '/events', event, widget.token);
    } catch (_) {}
    await saveLocal(event);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$category imehifadhiwa')));
    loadEvents();
  }

  @override
  Widget build(BuildContext context) {
    final shown = filter == 'Zote' ? events : events.where((e) => e['category'] == filter).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (var c in categories)
        Card(child: ListTile(
          leading: CircleAvatar(backgroundColor: (c['color'] as Color).withOpacity(0.15),
              child: Text('${c['emoji']}', style: const TextStyle(fontSize: 22))),
          title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          subtitle: Text('${events.where((e) => e['category'] == c['name']).length} zilizohifadhiwa'),
          trailing: const Icon(Icons.add_circle, color: Colors.green, size: 30),
          onTap: () => addEvent('${c['name']}'),
        )),
      const SizedBox(height: 16),
      Wrap(spacing: 8, children: [
        for (var f in ['Zote', 'Sherehe', 'Msiba', 'Nyingine'])
          ChoiceChip(label: Text(f), selected: filter == f,
              onSelected: (_) => setState(() => filter = f)),
      ]),
      const SizedBox(height: 12),
      if (loading)
        const Center(child: CircularProgressIndicator())
      else if (shown.isEmpty)
        const Card(child: Padding(padding: EdgeInsets.all(20),
            child: Text('Hakuna event bado. Bonyeza Sherehe, Msiba au Nyingine kuongeza.')))
      else
        for (var e in shown)
          Card(child: ListTile(
            leading: Text(e['category'] == 'Sherehe' ? '🎉' : e['category'] == 'Msiba' ? '🕊️' : '📌',
                style: const TextStyle(fontSize: 26)),
            title: Text('${e['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text([
              if ('${e['person'] ?? ''}'.isNotEmpty) 'Mhusika: ${e['person']}',
              if ('${e['date'] ?? ''}'.isNotEmpty) 'Tarehe: ${e['date']}',
              if ('${e['place'] ?? ''}'.isNotEmpty) 'Mahali: ${e['place']}',
              if ((e['amount'] ?? 0) != 0) 'Kiasi: TSh ${e['amount']}',
              if ('${e['note'] ?? ''}'.isNotEmpty) '${e['note']}',
            ].join('\n')),
          )),
    ]);
  }
}

class ChatPage extends StatefulWidget {
  final String token;
  final dynamic groupId;
  final String myName;
  const ChatPage({super.key, required this.token, required this.groupId, required this.myName});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  bool sending = false;

  String get localKey => 'chat_${widget.groupId}';

  @override
  void initState() {
    super.initState();
    loadMessages();
    timer = Timer.periodic(const Duration(seconds: 10), (_) => loadMessages());
  }

  @override
  void dispose() { timer?.cancel(); ctrl.dispose(); scroll.dispose(); super.dispose(); }

  Future<void> loadMessages() async {
    final prefs = await SharedPreferences.getInstance();
    var list = (prefs.getStringList(localKey) ?? [])
        .map((s) => Map<String, dynamic>.from(jsonDecode(s))).toList();
    try {
      final d = await api('GET', '/groups/${widget.groupId}/messages', null, widget.token);
      final serverList = d is List ? d : (d is Map ? (d['messages'] ?? []) : []);
      if (serverList is List && serverList.isNotEmpty) {
        list = serverList.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => messages = list);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
    });
  }

  Future<void> send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    final message = {
      'sender': widget.myName,
      'name': widget.myName,
      'message': text,
      'text': text,
      'group_id': widget.groupId,
      'time': DateTime.now().toIso8601String(),
    };
    ctrl.clear();
    try {
      await api('POST', '/groups/${widget.groupId}/messages', message, widget.token);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    final local = prefs.getStringList(localKey) ?? [];
    local.add(jsonEncode(message));
    await prefs.setStringList(localKey, local);
    if (mounted) setState(() => sending = false);
    loadMessages();
  }

  String timeText(dynamic t) {
    final d = DateTime.tryParse('${t ?? ''}');
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(child: messages.isEmpty
          ? const Center(child: Card(child: Padding(padding: EdgeInsets.all(20),
              child: Text('Hakuna ujumbe bado. Anza mazungumzo!'))))
          : ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.all(14),
              itemCount: messages.length,
              itemBuilder: (_, i) {
                final m = messages[i];
                final sender = '${m['sender'] ?? m['name'] ?? ''}';
                final mine = sender == widget.myName;
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                    decoration: BoxDecoration(
                      color: mine ? const Color(0xFFDCF8C6) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 4)],
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (!mine)
                        Text(sender, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20), fontSize: 12)),
                      Text('${m['message'] ?? m['text'] ?? ''}', style: const TextStyle(fontSize: 15)),
                      Text(timeText(m['time'] ?? m['created_at']),
                          style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    ]),
                  ),
                );
              },
            )),
      Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
        color: Colors.white.withOpacity(0.9),
        child: Row(children: [
          Expanded(child: TextField(
            controller: ctrl,
            onSubmitted: (_) => send(),
            decoration: InputDecoration(
              hintText: 'Andika ujumbe...',
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
            ),
          )),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 26,
            backgroundColor: const Color(0xFF1B5E20),
            child: IconButton(
              icon: Icon(sending ? Icons.hourglass_top : Icons.send, color: Colors.white),
              onPressed: send,
            ),
          ),
        ]),
      ),
    ]);
  }
}
        class SettingsPage extends StatefulWidget {
  final Map<String, dynamic> userData;
  const SettingsPage({super.key, required this.userData});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController mpesaCtrl;
  late final TextEditingController haloCtrl;
  late final TextEditingController airtelCtrl;

  String clean(String? v) => (v == null || v == 'Haijawekwa') ? '' : v;

  @override
  void initState() {
    super.initState();
    final acc = paymentAccountsNotifier.value;
    mpesaCtrl = TextEditingController(text: clean(acc['M-Pesa']));
    haloCtrl = TextEditingController(text: clean(acc['HaloPesa']));
    airtelCtrl = TextEditingController(text: clean(acc['Airtel Money']));
  }

  @override
  void dispose() {
    mpesaCtrl.dispose();
    haloCtrl.dispose();
    airtelCtrl.dispose();
    super.dispose();
  }

  void msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> pickProfilePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
  context: context,
  builder: (_) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.camera_alt),
          title: const Text('Piga picha'),
          onTap: () => Navigator.pop(context, ImageSource.camera),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library),
          title: const Text('Chagua kwenye gallery'),
          onTap: () => Navigator.pop(context, ImageSource.gallery),
        ),
      ],
    ),
  ),
);
if (source == null) return;
    final picked = await ImagePicker().pickImage(source:source, imageQuality: 80);
    if (picked == null) return;
    profilePhotoNotifier.value = picked.path;
    await savePrefs();
    setState(() {});
    msg('Picha ya profile imewekwa');
  }

  Future<void> pickWallpaper() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;
    customWallpaperPathNotifier.value = picked.path;
    await savePrefs();
    setState(() {});
    msg('Wallpaper ya picha imewekwa');
  }

  Future<void> saveAccounts() async {
    String val(TextEditingController c) => c.text.trim().isEmpty ? 'Haijawekwa' : c.text.trim();
    paymentAccountsNotifier.value = {
      'M-Pesa': val(mpesaCtrl),
      'HaloPesa': val(haloCtrl),
      'Airtel Money': val(airtelCtrl),
    };
    await savePrefs();
    msg('Akaunti za malipo zimehifadhiwa');
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.userData['member'];
    final name = m is Map ? '${m['name'] ?? 'Mwanachama'}' : 'Mwanachama';
    final phone = m is Map ? '${m['phone'] ?? '-'}' : '-';
    final role = m is Map ? '${m['role'] ?? 'member'}' : 'member';
    final colors = [const Color(0xFF1B5E20), const Color(0xFF0D47A1), const Color(0xFF4A148C),
      const Color(0xFFE65100), const Color(0xFF006064), const Color(0xFF880E4F)];

    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: Padding(padding: const EdgeInsets.all(16),
        child: Row(children: [
          InkWell(
            onTap: pickProfilePhoto,
            child: ValueListenableBuilder<String?>(
              valueListenable: profilePhotoNotifier,
              builder: (_, path, __) => Stack(children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: themeColorNotifier.value,
                  backgroundImage: (path != null && File(path).existsSync()) ? FileImage(File(path)) : null,
                  child: (path == null || !File(path).existsSync())
                      ? const Icon(Icons.person, color: Colors.white, size: 40) : null,
                ),
                const Positioned(right: 0, bottom: 0,
                    child: CircleAvatar(radius: 13, backgroundColor: Colors.green,
                        child: Icon(Icons.camera_alt, size: 14, color: Colors.white))),
              ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            Text('Simu: $phone'),
            Text('Nafasi: $role'),
            const Text('Bonyeza picha kuibadilisha', style: TextStyle(color: Colors.grey, fontSize: 12)),
          ])),
        ]))),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('AKAUNTI ZA MALIPO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(controller: mpesaCtrl, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'M-Pesa (Namba / Lipa)', hintText: 'Haijawekwa', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: haloCtrl, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'HaloPesa', hintText: 'Haijawekwa', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: airtelCtrl, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Airtel Money', hintText: 'Haijawekwa', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity,
              child: ElevatedButton.icon(onPressed: saveAccounts,
                  icon: const Icon(Icons.save), label: const Text('Hifadhi Akaunti za Malipo'))),
        ]))),
      KikobaSettingsSection(isAdmin: true),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('WALLPAPER YA APP', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: pickWallpaper,
                icon: const Icon(Icons.photo_library), label: const Text('Chagua Picha (Gallery)'))),
            if (customWallpaperPathNotifier.value != null)
              IconButton(tooltip: 'Ondoa picha', icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    customWallpaperPathNotifier.value = null;
                    await savePrefs();
                    setState(() {});
                  }),
          ]),
          const SizedBox(height: 12),
          ValueListenableBuilder<int>(
            valueListenable: wallpaperIndexNotifier,
            builder: (_, currentIdx, __) => GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.9),
              itemCount: appWallpapers.length,
              itemBuilder: (_, i) {
                final selected = customWallpaperPathNotifier.value == null && i == currentIdx;
                return InkWell(
                  onTap: () async {
                    customWallpaperPathNotifier.value = null;
                    wallpaperIndexNotifier.value = i;
                    await savePrefs();
                    setState(() {});
                  },
                  child: Container(
                    decoration: appWallpapers[i].copyWith(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: selected ? Colors.green : Colors.grey.shade400, width: selected ? 3 : 1),
                    ),
                    child: Align(alignment: Alignment.bottomCenter,
                      child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: const BoxDecoration(color: Colors.black54,
                            borderRadius: BorderRadius.vertical(bottom: Radius.circular(10))),
                        child: Text(wallpaperNames[i], textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 10)))),
                  ),
                );
              },
            ),
          ),
        ]))),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('RANGI YA APP', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: colors.map((c) => GestureDetector(
                    onTap: () async {
                      themeColorNotifier.value = c;
                      await savePrefs();
                      setState(() {});
                    },
                    child: CircleAvatar(backgroundColor: c, radius: 20,
                        child: themeColorNotifier.value == c ? const Icon(Icons.check, color: Colors.white) : null),
                  )).toList()),
        ]))),
      const SizedBox(height: 20),
      SizedBox(width: double.infinity, height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            icon: const Icon(Icons.logout),
            label: const Text('Toka (Logout)', style: TextStyle(fontSize: 16)),
            onPressed: () => Navigator.pushAndRemoveUntil(context,
                MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false),
          )),
    ]);
  }
}
        class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1B5E20), Color(0xFF4CAF50)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 28),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Image.asset(logoAsset, width: 300),
            ),
            const SizedBox(height: 24),
            const Text('Happy Family',
                style: TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: Colors.white)),
            const Text('Familia Yetu • Pamoja Daima',
                style: TextStyle(color: Colors.white70, fontSize: 16)),
            const SizedBox(height: 40),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 60),
              child: LinearProgressIndicator(color: Colors.amber, backgroundColor: Colors.white30),
            ),
          ],
        ),
      ),
    );
  }
}
        class ZaidiPage extends StatefulWidget {
  final String token;
  final dynamic groupId;
  final String myName;
  const ZaidiPage({super.key, required this.token, required this.groupId, required this.myName});
  @override
  State<ZaidiPage> createState() => _ZaidiPageState();
}

class _ZaidiPageState extends State<ZaidiPage> {
  final Map<String, List<Map<String, dynamic>>> data = {
    'Mikopo': [], 'Faini': [], 'Hisa': [], 'Mikutano': [],
  };

  final config = const {
    'Mikopo': {
      'emoji': '💰',
      'fields': ['Jina la mkopaji', 'Kiasi cha mkopo (TSh)', 'Riba (%)', 'Tarehe ya kulipa', 'Hali (inasubiri/imeidhinishwa/imelipwa)'],
      'path': '/loans',
    },
    'Faini': {
      'emoji': '⚠️',
      'fields': ['Jina la mwanachama', 'Sababu ya faini', 'Kiasi (TSh)', 'Tarehe', 'Hali (haijalipwa/imelipwa)'],
      'path': '/fines',
    },
    'Hisa': {
      'emoji': '📈',
      'fields': ['Jina la mwanachama', 'Idadi ya hisa', 'Thamani ya hisa moja (TSh)', 'Tarehe', 'Maelezo'],
      'path': '/shares',
    },
    'Mikutano': {
      'emoji': '🤝',
      'fields': ['Kichwa cha mkutano', 'Tarehe', 'Mahali', 'Waliohudhuria', 'Maamuzi yaliyofikiwa'],
      'path': '/meetings',
    },
  };

  @override
  void initState() { super.initState(); loadAll(); }

  Future<void> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (var type in data.keys) {
      final local = prefs.getStringList('zaidi_${widget.groupId}_$type') ?? [];
      data[type] = local.map((s) => Map<String, dynamic>.from(jsonDecode(s))).toList().reversed.toList();
    }
    if (mounted) setState(() {});
  }

  num totalOf(String type, int fieldIndex) {
    num total = 0;
    for (var item in data[type]!) {
      final values = (item['values'] as List?) ?? [];
      if (values.length > fieldIndex) total += num.tryParse('${values[fieldIndex]}') ?? 0;
    }
    return total;
  }

  Future<void> addItem(String type) async {
    final fields = (config[type]!['fields'] as List).cast<String>();
    final ctrls = [for (var _ in fields) TextEditingController()];
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Ongeza $type'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < fields.length; i++)
            Padding(padding: const EdgeInsets.only(bottom: 12),
              child: TextField(controller: ctrls[i],
                keyboardType: fields[i].contains('TSh') || fields[i].contains('Idadi') || fields[i].contains('Riba')
                    ? TextInputType.number : TextInputType.text,
                decoration: InputDecoration(labelText: fields[i], border: const OutlineInputBorder()))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hifadhi')),
        ],
      ),
    );
    if (ok != true || ctrls.first.text.trim().isEmpty) return;
    final item = {
      'type': type,
      'group_id': widget.groupId,
      'added_by': widget.myName,
      'values': ctrls.map((c) => c.text.trim()).toList(),
      'time': DateTime.now().toIso8601String(),
    };
    try {
      await api('POST', '${config[type]!['path']}', item, widget.token);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    final key = 'zaidi_${widget.groupId}_$type';
    final local = prefs.getStringList(key) ?? [];
    local.add(jsonEncode(item));
    await prefs.setStringList(key, local);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$type imehifadhiwa')));
    loadAll();
  }

  void openList(String type) {
    final fields = (config[type]!['fields'] as List).cast<String>();
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      appBar: AppBar(title: Text(type), actions: [
        IconButton(icon: const Icon(Icons.add), onPressed: () async {
          await addItem(type);
          if (mounted) Navigator.pop(context);
        }),
      ]),
      body: data[type]!.isEmpty
          ? Center(child: Card(child: Padding(padding: const EdgeInsets.all(20),
              child: Text('Hakuna $type bado. Bonyeza + kuongeza.'))))
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (var item in data[type]!)
                Card(child: ListTile(
                  leading: Text('${config[type]!['emoji']}', style: const TextStyle(fontSize: 26)),
                  title: Text('${(item['values'] as List).first}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text([
                    for (var i = 1; i < fields.length; i++)
                      if ('${(item['values'] as List)[i]}'.isNotEmpty)
                        '${fields[i]}: ${(item['values'] as List)[i]}',
                  ].join('\n')),
                )),
            ]),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await addItem(type);
          if (mounted) Navigator.pop(context);
        },
        child: const Icon(Icons.add),
      ),
    )));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Zaidi')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        for (var type in data.keys)
          Card(child: ListTile(
            leading: Text('${config[type]!['emoji']}', style: const TextStyle(fontSize: 28)),
            title: Text(type, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            subtitle: Text('${data[type]!.length} zilizohifadhiwa'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openList(type),
          )),
        const SizedBox(height: 16),
        Card(child: Padding(padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('📊 RIPOTI YA HARAKA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 10),
            Text('Mikopo yote: TSh ${totalOf('Mikopo', 1)}'),
            Text('Faini zote: TSh ${totalOf('Faini', 2)}'),
            Text('Hisa zote: ${totalOf('Hisa', 1)}'),
            Text('Mikutano: ${data['Mikutano']!.length}'),
          ]))),
        const SizedBox(height: 12),
        Card(child: ListTile(
          leading: const Text('✉️', style: TextStyle(fontSize: 28)),
          title: const Text('Mwaliko wa Kikundi', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('Namba ya kikundi chenu: ${widget.groupId}\nMpe mwanachama mpya namba hii ajiunge.'),
          isThreeLine: true,
        )),
      ]),
    );
  }
}
class KikobaSettingsSection extends StatefulWidget {
  final bool isAdmin;
  const KikobaSettingsSection({super.key, required this.isAdmin});
  @override
  State<KikobaSettingsSection> createState() => _KikobaSettingsSectionState();
}

class _KikobaSettingsSectionState extends State<KikobaSettingsSection> {
  final Map<String, dynamic> s = {
    'group_name': 'Happy Family',
    'goal_amount': 0,
    'contribution_cycle': 'Kila Mwezi',
    'grace_period_days': 0,
    'share_value': 0,
    'loan_interest_rate': 0.0,
    'max_loan_multiplier': 0,
    'late_fine_amount': 0,
    'language': 'Kiswahili',
    'notifications_enabled': true,
    'dark_mode': false,
    'biometric_lock': false,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('kikoba_settings');
    if (saved != null) {
      setState(() => s.addAll(jsonDecode(saved)));
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('kikoba_settings', jsonEncode(s));
    setState(() {});
  }

  void _edit(String key, String title, {bool isNumber = false, bool isFloat = false}) {
    if (!widget.isAdmin) return;
    final c = TextEditingController(text: '${s[key]}');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Badili $title'),
        content: TextField(
          controller: c,
          keyboardType: isNumber || isFloat ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: title),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('GHAIRI')),
          ElevatedButton(
            onPressed: () {
              final v = c.text.trim();
              s[key] = isNumber ? (int.tryParse(v) ?? s[key]) : isFloat ? (double.tryParse(v) ?? s[key]) : v;
              _save();
              Navigator.pop(context);
            },
            child: const Text('HIFADHI'),
          ),
        ],
      ),
    );
  }

  Widget _tile(String title, String subtitle, VoidCallback onTap) =>
      ListTile(title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: onTap);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Mipangilio ya Kikoba', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
        _tile('Jina la Kikoba', '${s['group_name']}', () => _edit('group_name', 'Jina la Kikoba')),
        _tile('Lengo la Akiba', 'TSh ${s['goal_amount']}', () => _edit('goal_amount', 'Lengo la Akiba', isNumber: true)),
        _tile('Mzunguko wa Michango', '${s['contribution_cycle']}', () => _edit('contribution_cycle', 'Mzunguko')),
        _tile('Siku za Neema', '${s['grace_period_days']} siku', () => _edit('grace_period_days', 'Siku za Neema', isNumber: true)),
        _tile('Thamani ya Hisa Moja', 'TSh ${s['share_value']}', () => _edit('share_value', 'Thamani ya Hisa', isNumber: true)),
        _tile('Riba ya Mkopo', '${s['loan_interest_rate']}%', () => _edit('loan_interest_rate', 'Riba (%)', isFloat: true)),
        _tile('Kiwango cha Juu cha Mkopo', '${s['max_loan_multiplier']}x akiba', () => _edit('max_loan_multiplier', 'Kiwango cha Mkopo', isNumber: true)),
        _tile('Faini ya Kuchelewa', 'TSh ${s['late_fine_amount']}', () => _edit('late_fine_amount', 'Faini', isNumber: true)),
        _tile('Lugha', '${s['language']}', () {
          s['language'] = s['language'] == 'Kiswahili' ? 'English' : 'Kiswahili';
          _save();
        }),
        SwitchListTile(
          title: const Text('Arifa'),
          value: s['notifications_enabled'],
          onChanged: (v) { s['notifications_enabled'] = v; _save(); },
        ),
        SwitchListTile(
          title: const Text('Mandhari (Dark Mode)'),
          value: s['dark_mode'],
          onChanged: (v) { s['dark_mode'] = v; _save(); },
        ),
        SwitchListTile(
          title: const Text('Biometric Lock'),
          value: s['biometric_lock'],
          onChanged: (v) { s['biometric_lock'] = v; _save(); },
        ),
      ],
    );
  }
}
