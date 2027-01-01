import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/numbipay_api.dart';
import 'screens/auth_screen.dart' show countries;
import 'screens/hub_wallet_screen.dart';

const apk = 'https://github.com/numbi08/numbipay-hub/releases/latest/download/app-debug.apk';

void main() => runApp(const MaterialApp(
    title: 'NumbiPay Hub', debugShowCheckedModeBanner: false, home: Gate()));

void support() => launchUrl(
    Uri.parse('https://wa.me/243992964774?text=Support%20NumbiPay%20Hub'),
    mode: LaunchMode.externalApplication);

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => setState(() => prefs = p));
  }

  void refresh() => setState(() {});

  Widget button(String tag, IconData icon, String label, VoidCallback tap, double bottom) => Positioned(
      right: 12,
      bottom: bottom,
      child: FloatingActionButton.extended(heroTag: tag, icon: Icon(icon), label: Text(label), onPressed: tap));

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final token = p.getString('token');
    if (token == null) return Login(p, refresh);
    return Stack(children: [
      HubWalletScreen(token: token),
      button('s', Icons.support_agent, 'Support', support, 175),
      button('p', Icons.group_add, 'Parrainage', () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => Referral(p, refresh))), 110),
    ]);
  }
}

class Login extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback done;
  const Login(this.prefs, this.done, {super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  bool register = false, busy = false;
  String country = '', birth = '';
  final email = TextEditingController();
  final password = TextEditingController();
  final again = TextEditingController();
  final name = TextEditingController();
  final ref = TextEditingController();

  void say(String s) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> send() async {
    if (register && password.text != again.text) return say('Mots de passe différents');
    setState(() => busy = true);
    try {
      final r = await http.post(
          Uri.parse('${NumbiPayApi.baseUrl}/api/account/${register ? 'register' : 'login'}'),
          body: jsonEncode({'email': email.text.trim(), 'password': password.text, 'name': name.text, 'country': country, 'birth': birth, 'ref': ref.text}));
      final d = jsonDecode(r.body);
      if (r.statusCode == 200) {
        await widget.prefs.setString('code', '${d['code']}');
        await widget.prefs.setString('name', '${d['name']}');
        await widget.prefs.setString('token', '${d['token']}');
        widget.done();
        return;
      }
      say('${d['error']}');
    } catch (_) {
      say('Connexion impossible');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget field(TextEditingController c, String label, {bool hide = false}) =>
      TextField(controller: c, obscureText: hide, decoration: InputDecoration(labelText: label));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('NumbiPay Hub'), backgroundColor: yellow),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          field(email, 'Gmail'),
          field(password, 'Mot de passe (8 minimum)', hide: true),
          if (register) ...[
            field(again, 'Répéter le mot de passe', hide: true),
            field(name, 'Nom complet'),
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pays'),
              items: [for (final c in countries) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => country = v ?? '',
            ),
            TextButton(
                onPressed: () async {
                  final d = await showDatePicker(context: context, initialDate: DateTime(2000), firstDate: DateTime(1900), lastDate: DateTime.now());
                  if (d != null) setState(() => birth = d.toIso8601String().substring(0, 10));
                },
                child: Text(birth.isEmpty ? 'Date de naissance' : birth)),
            field(ref, 'Code de parrainage (facultatif)'),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: busy ? null : send, child: Text(register ? 'Créer mon compte' : 'Se connecter')),
          TextButton(
              onPressed: () => setState(() => register = !register),
              child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte')),
          const TextButton(onPressed: support, child: Text('Support / Aide')),
        ]),
      );
}

class Referral extends StatelessWidget {
  final SharedPreferences prefs;
  final VoidCallback done;
  const Referral(this.prefs, this.done, {super.key});

  Future count() async {
    final r = await http.get(Uri.parse('${NumbiPayApi.baseUrl}/api/referrals'),
        headers: {'x-token': prefs.getString('token') ?? ''});
    return jsonDecode(r.body);
  }

  @override
  Widget build(BuildContext context) {
    final code = prefs.getString('code') ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Parrainage'), backgroundColor: yellow),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(prefs.getString('name') ?? '', style: const TextStyle(fontSize: 22)),
        SelectableText('Mon code : $code', style: const TextStyle(fontSize: 28)),
        FutureBuilder(
          future: count(),
          builder: (_, s) => Text(s.data?['total'] == null
              ? '...'
              : 'Filleuls : ${s.data['total']}   Actifs : ${s.data['actifs']}'),
        ),
        const Text('5 NUMBI par filleul actif et 10 % de ses minages.'),
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copier mon invitation'),
          onPressed: () => Clipboard.setData(ClipboardData(
              text: 'Installe NumbiPay Hub : $apk\nMon code de parrainage : $code')),
        ),
        TextButton(
          onPressed: () async {
            await prefs.clear();
            if (context.mounted) Navigator.pop(context);
            done();
          },
          child: const Text('Se déconnecter'),
        ),
      ]),
    );
  }
}
