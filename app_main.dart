import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const HappyFamilyApp());

class HappyFamilyApp extends StatelessWidget {
  const HappyFamilyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Happy Family',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  List<Map<String, dynamic>> members = [];
  List<Map<String, dynamic>> contributions = [];
  List<Map<String, dynamic>> announcements = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      members = _decode(p.getString('members'));
      contributions = _decode(p.getString('contributions'));
      announcements = _decode(p.getString('announcements'));
    });
  }

  List<Map<String, dynamic>> _decode(String? s) {
    if (s == null || s.isEmpty) return [];
    return (jsonDecode(s) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('members', jsonEncode(members));
    await p.setString('contributions', jsonEncode(contributions));
    await p.setString('announcements', jsonEncode(announcements));
  }

  int get totalContributions => contributions.fold(
      0, (sum, c) => sum + (int.tryParse('${c['amount']}') ?? 0));

  String money(int v) {
    final s = v.toString();
    final b = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return 'TSh $b';
  }

  Future<void> _addDialog({
    required String title,
    required List<String> labels,
    required void Function(List<String>) onSave,
  }) async {
    final controllers =
        List.generate(labels.length, (_) => TextEditingController());
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < labels.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: controllers[i],
                    keyboardType: labels[i].contains('Kiasi')
                        ? TextInputType.number
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: labels[i],
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ghairi')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hifadhi')),
        ],
      ),
    );
    if (ok == true) {
      onSave(controllers.map((c) => c.text.trim()).toList());
      await _save();
      setState(() {});
    }
  }

  void _onAdd() {
    if (_tab == 1) {
      _addDialog(
        title: 'Ongeza Mwanachama',
        labels: ['Jina kamili', 'Namba ya simu'],
        onSave: (v) {
          if (v[0].isNotEmpty) members.add({'name': v[0], 'phone': v[1]});
        },
      );
    } else if (_tab == 2) {
      _addDialog(
        title: 'Ongeza Mchango',
        labels: ['Jina la mchangiaji', 'Kiasi (TSh)', 'Sababu'],
        onSave: (v) {
          if (v[0].isNotEmpty) {
            contributions.insert(0,
                {'name': v[0], 'amount': v[1], 'reason': v[2]});
          }
        },
      );
    } else if (_tab == 3) {
      _addDialog(
        title: 'Tangazo Jipya',
        labels: ['Kichwa', 'Ujumbe'],
        onSave: (v) {
          if (v[0].isNotEmpty) {
            announcements.insert(0, {'title': v[0], 'body': v[1]});
          }
        },
      );
    }
  }

  Widget _empty(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );

  Widget _home() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.teal,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Karibu Happy Family',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Jumla ya michango: ${money(totalContributions)}',
                    style: const TextStyle(color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _stat('Wanachama', '${members.length}', Icons.people)),
            const SizedBox(width: 12),
            Expanded(
                child: _stat('Michango', '${contributions.length}', Icons.payments)),
            const SizedBox(width: 12),
            Expanded(
                child: _stat('Matangazo', '${announcements.length}', Icons.campaign)),
          ],
        ),
        const SizedBox(height: 24),
        const Text('Matangazo ya karibuni',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (announcements.isEmpty)
          const Text('Hakuna matangazo bado.')
        else
          ...announcements.take(3).map((a) => Card
