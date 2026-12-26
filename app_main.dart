import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

const String baseUrl = 'https://happy-family-api.onrender.com';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Happy Family',
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      home: const LoginPage(),
    );
  }
}

Future<Map<String, dynamic>> apiPost(String path, Map body, [String? token]) async {
  final client = HttpClient();
  final req = await client.postUrl(Uri.parse('$baseUrl$path'));
  req.headers.contentType = ContentType.json;
  if (token != null) req.headers.set('x-token', 'Bearer $token');
  req.write(jsonEncode(body));
  final res = await req.close();
  final text = await res.transform(utf8.decoder).join();
  client.close();
  final data = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
  if (res.statusCode >= 400) throw Exception(data['detail'] ?? text);
  return Map<String, dynamic>.from(data);
}

Future<Map<String, dynamic>> apiGet(String path, String token) async {
  final client = HttpClient();
  final req = await client.getUrl(Uri.parse('$baseUrl$path'));
  req.headers.set('x-token', 'Bearer $token');
  final res = await req.close();
  final text = await res.transform(utf8.decoder).join();
  client.close();
  final data = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
  if (res.statusCode >= 400) throw Exception(data['detail'] ?? text);
  return Map<String, dynamic>.from(data);
}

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
      final data = await apiPost('/login', {
        'phone': phone.text.trim(),
        'pin': pin.text.trim(),
      });
      final token = (data['token'] ?? data['access_token']).toString();
      if (!mounted) return;
      Navigator.pushReplacement(context,
        MaterialPageRoute(builder: (_) => HomePage(token: token, user: data)));
    } catch (e) {
      setState(() => error = 'Imeshindikana: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.family_restroom, size: 80, color: Colors.green),
          const SizedBox(height: 16),
          const Text('Happy Family', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 32),
          TextField(controller: phone, keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Namba ya simu', border: OutlineInputBorder())),
          const SizedBox(height: 16),
          TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'PIN', border: OutlineInputBorder())),
          if (error.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(error, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 24),
          SizedBox(width: double.infinity, height: 50,
            child: ElevatedButton(
              onPressed: loading ? null : login,
              child: Text(loading ? 'Inaingia...' : 'Ingia'))),
        ]),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  final String token;
  final Map<String, dynamic> user;
  const HomePage({super.key, required this.token, required this.user});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? dashboard;
  String error = '';

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final d = await apiGet('/dashboard', widget.token);
      setState(() { dashboard = d; error = ''; });
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.user['member'];
    final name = member is Map ? (member['name'] ?? '') : '';
    return Scaffold(
      appBar: AppBar(title: Text('Karibu $name'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: load),
        IconButton(icon: const Icon(Icons.logout), onPressed: () =>
          Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => const LoginPage()))),
      ]),
      body: error.isNotEmpty
        ? Center(child: Text('Hitilafu: $error'))
        : dashboard == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: dashboard!.entries.map((e) => Card(
                child: ListTile(
                  title: Text(e.key),
                  trailing: Text('${e.value}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ))).toList()),
    );
  }
}
