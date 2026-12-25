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
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  int tab = 0;
  List members = [];
  List contributions = [];
  List announcements = [];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future loadData() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      members = decodeList(p.getString('members'));
      contributions = decodeList(p.getString('contributions'));
      announcements = decodeList(p.getString('announcements'));
    });
  }

  List decodeList(String? s) {
    if (s == null || s.isEmpty) return [];
    return jsonDecode(s) as List;
  }

  Future saveData() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('members', jsonEncode(members));
    await p.setString('contributions', jsonEncode(contributions));
    await p.setString('announcements', jsonEncode(announcements));
  }

  int totalMoney() {
    int sum = 0;
    for (final c in contributions) {
      sum += int.tryParse(c['amount'].toString()) ?? 0;
    }
    return sum;
  }

  Future addDialog(String title, List<String> labels,
      void Function(List<String>) onSave) async {
    final controllers =
        List.generate(labels.length, (i) => TextEditingController());
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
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
                      border: const OutlineInputBorder()),
                ),
              ),
          ]),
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
      await saveData();
      setState(() {});
    }
  }

  void onAdd() {
    if (tab == 1) {
      addDialog('Ongeza Mwanachama', ['Jina kamili', 'Namba ya simu'],
          (v) {
        if (v[0].isNotEmpty) members.add({'name': v[0], 'phone': v[1]});
      });
    } else if (tab == 2) {
      addDialog('Ongeza Mchango', ['Jina', 'Kiasi (TSh)', 'Sababu'], (v) {
        if (v[0].isNotEmpty) {
          contributions
              .insert(0, {'name': v[0], 'amount': v[1], 'reason': v[2]});
        }
      });
    } else if (tab == 3) {
      addDialog('Tangazo Jipya', ['Kichwa', 'Ujumbe'], (v) {
        if (v[0].isNotEmpty) {
          announcements.insert(0, {'title': v[0], 'body': v[1]});
        }
      });
    }
  }

  Widget statCard(String label, int value, IconData icon) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Icon(icon, color: Colors.teal),
            const SizedBox(height: 8),
            Text(value.toString(),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(label),
          ]),
        ),
      ),
    );
  }

  Widget homeTab() {
    return ListView(padding: const EdgeInsets.all(16), children: [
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
                Text('Jumla ya michango: TSh ${totalMoney()}',
                    style: const TextStyle(color: Colors.white)),
              ]),
        ),
      ),
      const SizedBox(height: 16),
      Row(children: [
        statCard('Wanachama', members.length, Icons.people),
        statCard('Michango', contributions.length, Icons.payments),
        statCard('Matangazo', announcements.length, Icons.campaign),
      ]),
      const SizedBox(height: 24),
      const Text('Matangazo ya karibuni',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      if (announcements.isEmpty) const Text('Hakuna matangazo bado.'),
      for (final a in announcements.take(3))
        Card(
            child: ListTile(
          leading: const Icon(Icons.campaign, color: Colors.teal),
          title: Text(a['title'].toString()),
          subtitle: Text(a['body'].toString()),
        )),
    ]);
  }

  Widget listTab(List items, String emptyText, IconData icon,
      String Function(dynamic) title, String Function(dynamic) subtitle) {
    if (items.isEmpty) {
      return Center(child: Text(emptyText, textAlign: TextAlign.center));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, i) => Card(
          child: ListTile(
        leading: Icon(icon, color: Colors.teal),
        title: Text(title(items[i])),
        subtitle: Text(subtitle(items[i])),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Happy Family', 'Wanachama', 'Michango', 'Matangazo'];
    final pages = [
      homeTab(),
      listTab(members, 'Hakuna wanachama bado.\nBonyeza + kuongeza.',
          Icons.person, (m) => m['name'].toString(),
          (m) => m['phone'].toString()),
      listTab(contributions, 'Hakuna michango bado.\nBonyeza + kuongeza.',
          Icons.payments, (c) => c['name'].toString(),
          (c) => 'TSh ${c['amount']} - ${c['reason']}'),
      listTab(announcements, 'Hakuna matangazo bado.\nBonyeza + kuongeza.',
          Icons.campaign, (a) => a['title'].toString(),
          (a) => a['body'].toString()),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(titles[tab])),
      body: pages[tab],
      floatingActionButton: tab == 0
          ? null
          : FloatingActionButton(
              onPressed: onAdd, child: const Icon(Icons.add)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Nyumbani'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Wanachama'),
          NavigationDestination(icon: Icon(Icons.payments), label: 'Michango'),
          NavigationDestination(
              icon: Icon(Icons.campaign), label: 'Matangazo'),
        ],
      ),
    );
  }
}
