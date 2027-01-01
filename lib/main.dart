import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/numbipay_api.dart';
import 'screens/auth_screen.dart' show countries;
import 'screens/hub_wallet_screen.dart';

const String apkUrl =
    'https://github.com/numbi08/numbipay-hub/releases/latest/download/app-debug.apk';
const Color yellow = Colors.amber;
const String whatsappNumber = '243992964774';
const String googleServerClientId =
    'TON_WEB_CLIENT_ID.apps.googleusercontent.com';

void main() => runApp(const NumbiPayApp());

class NumbiPayApp extends StatelessWidget {
  const NumbiPayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NumbiPay Hub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: yellow,
      ),
      home: const Gate(),
    );
  }
}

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
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => prefs = p);
    });
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    if (p == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final token = p.getString('token');
    if (token == null || token.isEmpty) {
      return Login(p, refresh);
    }

    return Scaffold(
      body: Stack(
        children: [
          HubWalletScreen(token: token),
          Positioned(
            right: 12,
            bottom: 175,
            child: FloatingActionButton.extended(
              heroTag: 'support_fab',
              icon: const Icon(Icons.support_agent),
              label: const Text('Support'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SupportPage(prefs: p)),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 110,
            child: FloatingActionButton.extended(
              heroTag: 'referral_fab',
              icon: const Icon(Icons.group_add),
              label: const Text('Parrainage'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => Referral(p, refresh)),
              ),
            ),
          ),
        ],
      ),
    );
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
  bool register = false;
  bool busy = false;
  String country = '';
  String birth = '';

  final email = TextEditingController();
  final password = TextEditingController();
  final again = TextEditingController();
  final name = TextEditingController();
  final ref = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    again.dispose();
    name.dispose();
    ref.dispose();
    super.dispose();
  }

  void say(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> send() async {
    if (register && password.text != again.text) {
      say('Mots de passe différents');
      return;
    }

    setState(() => busy = true);
    try {
      final route = register ? 'register' : 'login';
      final r = await http.post(
        Uri.parse('${NumbiPayApi.baseUrl}/api/account/$route'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email.text.trim(),
          'password': password.text,
          'name': name.text.trim(),
          'country': country,
          'birth': birth,
          'ref': ref.text.trim(),
        }),
      );

      final d = jsonDecode(r.body) as Map<String, dynamic>;
      if (r.statusCode == 200) {
        await widget.prefs.setString('code', '${d['code'] ?? ''}');
        await widget.prefs.setString('name', '${d['name'] ?? ''}');
        await widget.prefs.setString('email', email.text.trim());
        await widget.prefs.setString('token', '${d['token'] ?? ''}');
        widget.done();
        return;
      }
      say('${d['error'] ?? 'Erreur de connexion'}');
    } catch (_) {
      say('Connexion impossible');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> signInGoogle() async {
    setState(() => busy = true);
    try {
      final gsi = GoogleSignIn(serverClientId: googleServerClientId);
      final account = await gsi.signIn();
      if (account == null) {
        return;
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        say('idToken Google introuvable');
        return;
      }

      final r = await http.post(
        Uri.parse('${NumbiPayApi.baseUrl}/api/auth/google'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'idToken': idToken}),
      );

      final d = jsonDecode(r.body) as Map<String, dynamic>;
      if (r.statusCode == 200 && d['ok'] == true) {
        final user = (d['user'] as Map?) ?? {};
        final resolvedEmail = '${user['email'] ?? account.email}';
        final resolvedName = '${user['name'] ?? account.displayName ?? ''}';

        await widget.prefs.setString('email', resolvedEmail);
        await widget.prefs.setString('name', resolvedName);

        final sessionToken = d['token']?.toString();
        if (sessionToken != null && sessionToken.isNotEmpty) {
          await widget.prefs.setString('token', sessionToken);
          widget.done();
          return;
        }

        say('Compte Google enregistré ($resolvedEmail). Connectez-vous pour ouvrir le portefeuille.');
      } else {
        say('${d['error'] ?? 'Erreur Google (${r.statusCode})'}');
      }
    } catch (e) {
      say('Connexion Google échouée : $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(TextEditingController c, String label, {bool hide = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          obscureText: hide,
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NumbiPay Hub'), backgroundColor: yellow),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          field(email, 'Gmail'),
          field(password, 'Mot de passe (8 minimum)', hide: true),
          if (register) ...[
            field(again, 'Répéter le mot de passe', hide: true),
            field(name, 'Nom complet'),
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pays'),
              items: [
                for (final c in countries)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => country = v ?? '',
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: DateTime(2000),
                  firstDate: DateTime(1900),
                  lastDate: DateTime.now(),
                );
                if (d != null && mounted) {
                  setState(() => birth = d.toIso8601String().substring(0, 10));
                }
              },
              child: Text(birth.isEmpty ? 'Date de naissance' : birth),
            ),
            field(ref, 'Code de parrainage (facultatif)'),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy ? null : send,
            child: Text(register ? 'Créer mon compte' : 'Se connecter'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.login),
            label: const Text('Continuer avec Google'),
            onPressed: busy ? null : signInGoogle,
          ),
          TextButton(
            onPressed: () => setState(() => register = !register),
            child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte'),
          ),
          TextButton.icon(
            icon: const Icon(Icons.support_agent),
            label: const Text('Support / Aide'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SupportPage(prefs: widget.prefs),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SupportPage extends StatefulWidget {
  final SharedPreferences prefs;

  const SupportPage({super.key, required this.prefs});

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  final emailCtrl = TextEditingController();
  final msgCtrl = TextEditingController();
  String category = 'p2p';
  bool sending = false;
  String? status;

  @override
  void initState() {
    super.initState();
    emailCtrl.text = widget.prefs.getString('email') ?? '';
  }

  @override
  void dispose() {
    emailCtrl.dispose();
    msgCtrl.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final msg = msgCtrl.text.trim();
    if (msg.isEmpty) {
      setState(() => status = 'Entrez votre message.');
      return;
    }

    setState(() {
      sending = true;
      status = null;
    });

    try {
      final r = await http.post(
        Uri.parse('${NumbiPayApi.baseUrl}/api/support'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_email': emailCtrl.text.trim(),
          'category': category,
          'message': msg,
        }),
      );

      if (r.statusCode == 201) {
        final d = jsonDecode(r.body) as Map<String, dynamic>;
        msgCtrl.clear();
        setState(() => status = 'Ticket #${d['id']} enregistré.');
      } else {
        setState(() => status = 'Erreur serveur (${r.statusCode}).');
      }
    } catch (_) {
      setState(() => status = 'Réseau indisponible, utilisez WhatsApp.');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> openWhatsApp() async {
    final text = Uri.encodeComponent(
      'Support NumbiPay Hub ($category) : ${msgCtrl.text.trim()}',
    );
    final uri = Uri.parse('https://wa.me/$whatsappNumber?text=$text');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Support'), backgroundColor: yellow),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: emailCtrl,
            decoration: const InputDecoration(labelText: 'Votre e-mail'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(labelText: 'Catégorie'),
            items: const [
              DropdownMenuItem(value: 'p2p', child: Text('P2P / Mobile Money')),
              DropdownMenuItem(value: 'auth', child: Text('Connexion / Compte')),
              DropdownMenuItem(value: 'general', child: Text('Autre')),
            ],
            onChanged: (v) => setState(() => category = v ?? 'general'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: msgCtrl,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Décrivez votre problème'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: sending ? null : submit,
            child: Text(sending ? 'Envoi...' : 'Envoyer le ticket'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.chat),
            label: const Text('WhatsApp (+243992964774)'),
            onPressed: openWhatsApp,
          ),
          if (status != null) ...[
            const SizedBox(height: 12),
            Text(status!),
          ],
        ],
      ),
    );
  }
}

class Referral extends StatelessWidget {
  final SharedPreferences prefs;
  final VoidCallback done;

  const Referral(this.prefs, this.done, {super.key});

  Future> count() async {
    final r = await http.get(
      Uri.parse('${NumbiPayApi.baseUrl}/api/referrals'),
      headers: {'x-token': prefs.getString('token') ?? ''},
    );
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  @override
  Widget build(BuildContext context) {
    final code = prefs.getString('code') ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Parrainage'), backgroundColor: yellow),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            prefs.getString('name') ?? '',
            style: const TextStyle(fontSize: 22),
          ),
          SelectableText('Mon code : $code', style: const TextStyle(fontSize: 28)),
          FutureBuilder>(
            future: count(),
            builder: (_, s) => Text(
              s.data?['total'] == null
                  ? '...'
                  : 'Filleuls : ${s.data!['total']}   Actifs : ${s.data!['actifs']}',
            ),
          ),
          const Text('5 NUMBI par filleul et 10 % de ses minages.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copier mon invitation'),
            onPressed: () {
              Clipboard.setData(
                ClipboardData(
                  text:
                      'Installe NumbiPay Hub : $apkUrl\nMon code de parrainage : $code',
                ),
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copié. Collez-le dans WhatsApp.')),
              );
            },
          ),
          TextButton(
            onPressed: () async {
              await prefs.clear();
              if (context.mounted) Navigator.pop(context);
              done();
            },
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
  }
}
