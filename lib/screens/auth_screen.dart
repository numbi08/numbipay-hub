import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/numbipay_api.dart';
import 'hub_wallet_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  bool register = false, busy = false;
  final f = {
    for (final k in ['email', 'password', 'again', 'name', 'country', 'birth', 'ref'])
      k: TextEditingController()
  };

  void say(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> send() async {
    if (register && f['password']!.text != f['again']!.text) {
      return say('Les mots de passe sont différents');
    }
    setState(() => busy = true);
    try {
      final r = await http.post(
        Uri.parse('${NumbiPayApi.baseUrl}/api/account/${register ? 'register' : 'login'}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({for (final e in f.entries) e.key: e.value.text}),
      );
      final d = jsonDecode(r.body);
      if (!mounted) return;
      if (r.statusCode == 200) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HubWalletScreen()));
        return;
      }
      say('${d['error']}');
    } catch (_) {
      if (mounted) say('Connexion impossible');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget field(String key, String label, {bool hide = false}) => TextField(
        controller: f[key],
        obscureText: hide,
        decoration: InputDecoration(labelText: label),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('NumbiPay Hub'), backgroundColor: const Color(0xFFF0B90B)),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            field('email', 'Gmail'),
            field('password', 'Mot de passe (8 minimum)', hide: true),
            if (register) ...[
              field('again', 'Répéter le mot de passe', hide: true),
              field('name', 'Nom complet'),
              field('country', 'Pays'),
              field('birth', 'Date de naissance (JJ/MM/AAAA)'),
              field('ref', 'Code de parrainage (facultatif)'),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : send,
              child: Text(register ? 'Créer mon compte' : 'Se connecter'),
            ),
            TextButton(
              onPressed: () => setState(() => register = !register),
              child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte'),
            ),
          ],
        ),
      );
}
