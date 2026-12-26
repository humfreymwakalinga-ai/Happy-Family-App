import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

const String baseUrl = 'https://happy-family-app.onrender.com';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Happy Family',
        theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
        home: const LoginPage(),
      );
}

Future<dynamic> api(String method, String path, [Map? body, String? token]) async {
  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 90);
  final uri = Uri.parse('$baseUrl$path');
  final req = method == 'GET' ? await client.getUrl(uri) : await client.postUrl(uri);
  req.headers.contentType = ContentType.json;
  if (token != null) req.headers.set('x-token', 'Bearer $token');
  if (body != null) req.write(jsonEncode(body));
  final res = await req.close();
  final text = await res.transform(utf8.decoder).join();
  client.close();
  final data = text.isEmpty ? {} : jsonDecode(text);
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
      MaterialPageRoute(
          builder: (_) => HomePage(data: Map<String, dynamic>.from(data))),
      (_) => false);
}

Widget field(TextEditingController c, String label,
        {bool obscure = false, TextInputType? type}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
          controller: c,
          obscureText: obscure,
          keyboardType: type,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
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
      setState(() => error = 'Imeshindikana: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.family_restroom, size: 80, color: Colors.green),
            const SizedBox(height: 16),
            const Text('Happy Family',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 32),
            field(phone, 'Namba ya simu', type: TextInputType.phone),
            field(pin, 'PIN au password', obscure: true),
            if (error.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 16),
                  child: Text(error, style: const TextStyle(color: Colors.red))),
            SizedBox(width: double.infinity, height: 50,
                child: ElevatedButton(
                    onPressed: loading ? null : login,
                    child: Text(loading ? 'Inaingia, subiri...' : 'Ingia'))),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RegisterPage())),
              child: const Text('Huna akaunti? Tengeneza akaunti'),
            ),
          ]),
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
  final pin = TextEditingController();
  final confirm = TextEditingController();
  bool loading = false;
  String error = '';

  Future<void> register() async {
    if (group.text.trim().isEmpty || name.text.trim().isEmpty ||
        phone.text.trim().isEmpty || pin.text.trim().length < 4) {
      setState(() => error = 'Jaza kila kitu, PIN/password iwe herufi 4 au zaidi');
      return;
    }
    if (pin.text.trim() != confirm.text.trim()) {
      setState(() => error = 'PIN/password hazifanani, jaribu tena');
      return;
    }
    setState(() { loading = true; error = ''; });
    try {
      await api('POST', '/groups', {
        'name': group.text.trim(),
        'group_name': group.text.trim(),
        'admin_name': name.text.trim(),
        'phone': phone.text.trim(),
        'admin_phone': phone.text.trim(),
        'pin': pin.text.trim(),
        'admin_pin': pin.text.trim(),
      });
      if (!mounted) return;
      await doLogin(context, phone.text.trim(), pin.text.trim());
    } catch (e) {
      setState(() => error = 'Imeshindikana: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tengeneza akaunti')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const SizedBox(height: 24),
            field(group, 'Jina la group (mfano: Familia ya Juma)'),
            field(name, 'Jina lako'),
            field(phone, 'Namba yako ya simu', type: TextInputType.phone),
            field(pin, 'Tengeneza PIN au password', obscure: true),
            field(confirm, 'Rudia PIN au password', obscure: true),
            if (error.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 16),
                  child: Text(error, style: const TextStyle(color: Colors.red))),
            SizedBox(width: double.infinity, height: 50,
                child: ElevatedButton(
                    onPressed: loading ? null : register,
                    child: Text(loading ? 'Inatengeneza, subiri...' : 'Tengeneza akaunti'))),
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

  String get token =>
      (widget.data['token'] ?? widget.data['access_token'] ?? '').toString();

  dynamic get groupId {
    if (widget.data['group_id'] != null) return widget.data['group_id'];
    final m = widget.data['member'];
    if (m is Map && m['group_id'] != null) return m['group_id'];
    final g = widget.data['group'];
    if (g is Map) return g['id'];
    return null;
  }

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      if (groupId == null) throw Exception('group_id haikupatikana: ${widget.data}');
      final d = await api('GET', '/groups/$groupId/dashboard', null, token);
      setState(() { dash = Map<String, dynamic>.from(d); error = ''; });
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  void msg(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> form(String title, List<String> fields, String path,
      Map<String, dynamic> Function(Map<String, String>) build) async {
    final ctrls = {for (var f in fields) f: TextEditingController()};
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var f in fields)
              Padding(padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(controller: ctrls[f],
                      keyboardType: (f.contains('amount') || f.contains('id') || f == 'phone')
                          ? TextInputType.number : TextInputType.text,
                      decoration: InputDecoration(labelText: f, border: const OutlineInputBorder()))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hifadhi')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api('POST', path,
          build({for (var e in ctrls.entries) e.key: e.value.text.trim()}), token);
      msg('Imehifadhiwa');
      load();
    } catch (e) {
      msg('Hitilafu: $e');
    }
  }

  Future<void> decide(String kind, dynamic id, bool approve) async {
    try {
      await api('POST', '/$kind/$id/${approve ? 'approve' : 'reject'}', {}, token);
      msg(approve ? 'Imeidhinishwa' : 'Imekataliwa');
      load();
    } catch (e) {
      msg('Hitilafu: $e');
    }
  }

  String fmt(dynamic v) {
    if (v is Map) {
      return v.entries
          .where((e) => e.value is! Map && e.value is! List)
          .map((e) => '${e.key}: ${e.value}')
          .join('\n');
    }
    return '$v';
  }

  List<Widget> section(String key, dynamic value) {
    if (value is List) {
      final kind = key.contains('expense') ? 'expenses' : 'contributions';
      return [
        Padding(padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Text('$key (${value.length})',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        if (value.isEmpty) const Text('Hakuna bado'),
        for (var item in value)
          Card(child: ListTile(
            title: Text(item is Map
                ? '${item['name'] ?? item['title'] ?? item['amount'] ?? item['id'] ?? ''}'
                : '$item'),
            subtitle: Text(fmt(item)),
            trailing: (item is Map && item['id'] != null &&
                    '${item['status'] ?? ''}'.toLowerCase().contains('pending'))
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.check, color: Colors.green),
                        onPressed: () => decide(kind, item['id'], true)),
                    IconButton(icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: () => decide(kind, item['id'], false)),
                  ])
                : null,
          )),
      ];
    }
    if (value is Map) {
      return [
        Padding(padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Text(key, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        Card(child: ListTile(title: Text(fmt(value)))),
      ];
    }
    return [
      Card(child: ListTile(
        title: Text(key),
        trailing: Text('$value',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      )),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.data['member'];
    final name = m is Map ? (m['name'] ?? '') : '';
    return Scaffold(
      appBar: AppBar(title: Text('Karibu $name'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: load),
        IconButton(icon: const Icon(Icons.logout), onPressed: () =>
            Navigator.pushAndRemoveUntil(context,
                MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false)),
      ]),
      body: error.isNotEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Hitilafu: $error')))
          : dash == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.person_add),
                      label: const Text('Mwanachama'),
                      onPressed: () => form('Ongeza mwanachama',
                          ['name', 'phone', 'pin', 'role'], '/members',
                          (v) => {...v, 'role': v['role']!.isEmpty ? 'member' : v['role']}),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.payments),
                      label: const Text('Mchango'),
                      onPressed: () => form('Ongeza mchango',
                          ['member_id', 'amount', 'note'], '/contributions',
                          (v) => {
                                'member_id': int.tryParse(v['member_id']!) ?? v['member_id'],
                                'amount': num.tryParse(v['amount']!) ?? 0,
                                'note': v['note'], 'description': v['note'],
                              }),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.shopping_cart),
                      label: const Text('Matumizi'),
                      onPressed: () => form('Ongeza matumizi',
                          ['title', 'amount', 'description'], '/expenses',
                          (v) => {
                                'title': v['title'],
                                'amount': num.tryParse(v['amount']!) ?? 0,
                                'description': v['description'],
                                'category': v['title'],
                              }),
                    ),
                  ]),
                  for (var e in dash!.entries) ...section(e.key, e.value),
                ]),
    );
  }
}
