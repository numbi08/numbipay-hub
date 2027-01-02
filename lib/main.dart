import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/numbipay_api.dart';
import 'screens/auth_screen.dart' show countries;
import 'screens/hub_wallet_screen.dart';
import 'screens/extra.dart';

const apk = 'https://github.com/numbi08/numbipay-hub/releases/latest/download/app-debug.apk';

Widget privacy() => TextButton(
    onPressed: () => launchUrl(Uri.parse('${NumbiPayApi.baseUrl}/confidentialite'),
        mode: LaunchMode.externalApplication),
    child: const Text('Confidentialité et cookies'));

void main() => runApp(const MaterialApp(
    title: 'NumbiPay Hub', debugShowCheckedModeBanner: false, home: Gate()));

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  SharedPreferences? prefs;
  bool unlocked = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => setState(() {
          prefs = p;
          unlocked = p.getString('pin') == null;
        }));
  }

  void refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final token = p.getString('token');
    if (token == null) return Login(p, refresh);
    if (!unlocked && p.getString('pin') != null) {
      return PinLock(p, () => setState(() => unlocked = true), () async {
        for (final k in ['token', 'pin', 'pin_fails']) {
          await p.remove(k);
        }
        unlocked = true;
        refresh();
      });
    }
    return Stack(children: [
      HubWalletScreen(token: token),
      Positioned(
        top: MediaQuery.of(context).padding.top + 8,
        right: 60,
        child: FloatingActionButton.small(
          child: const Icon(Icons.person),
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => Account(p, refresh))),
        ),
      ),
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

  Future<void> google() async {
    setState(() => busy = true);
    try {
      final g = GoogleSignIn(
          scopes: ['email'],
          serverClientId:
              '286690907547-rd8o8f90jdht68vhba4sif3l7sr3pits.apps.googleusercontent.com');
      await g.signOut();
      final account = await g.signIn();
      if (account != null) {
        final auth = await account.authentication;
        final r = await http.post(Uri.parse('${NumbiPayApi.baseUrl}/api/account/google'),
            body: jsonEncode({'idToken': auth.idToken, 'ref': ref.text}));
        final d = jsonDecode(r.body);
        if (r.statusCode == 200) {
          await widget.prefs.setString('code', '${d['code']}');
          await widget.prefs.setString('name', '${d['name']}');
          await widget.prefs.setString('token', '${d['token']}');
          widget.done();
          return;
        }
        say('${d['error']}');
      }
    } catch (e) {
      say('Connexion Google impossible : $e');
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
          OutlinedButton.icon(
              onPressed: busy ? null : google,
              icon: const Icon(Icons.login),
              label: const Text('Continuer avec Google')),
          privacy(),
          TextButton(
              onPressed: () => setState(() => register = !register),
              child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte')),
        ]),
      );
}

class Account extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback done;
  const Account(this.prefs, this.done, {super.key});
  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends State<Account> {
  late final code = widget.prefs.getString('code') ?? '';
  late final name = TextEditingController(text: widget.prefs.getString('name') ?? '');

  Future count() async {
    final r = await http.get(Uri.parse('${NumbiPayApi.baseUrl}/api/referrals'),
        headers: {'x-token': widget.prefs.getString('token') ?? ''});
    return jsonDecode(r.body);
  }

  Future<void> photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 400, imageQuality: 70);
    if (x == null) return;
    await widget.prefs.setString('photo_$code', base64Encode(await x.readAsBytes()));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final saved = widget.prefs.getString('photo_$code');
    return Scaffold(
      appBar: AppBar(title: const Text('Mon compte'), backgroundColor: yellow),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(
          child: GestureDetector(
            onTap: photo,
            child: CircleAvatar(
              radius: 55,
              backgroundImage: saved == null ? null : MemoryImage(base64Decode(saved)),
              child: saved == null ? const Icon(Icons.add_a_photo, size: 40) : null,
            ),
          ),
        ),
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Mon nom'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.save),
          label: const Text('Enregistrer'),
          onPressed: () async {
            await widget.prefs.setString('name', name.text.trim());
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Profil enregistré')));
            }
          },
        ),
        for (final item in <(IconData, String, Widget)>[
          (Icons.security, 'Sécurité', Security(widget.prefs)),
          (Icons.verified_user, 'KYC (option)', const Kyc()),
          (Icons.description, 'Livre blanc', const WhitePaper()),
        ])
          ListTile(
            leading: Icon(item.$1),
            title: Text(item.$2),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => item.$3)),
          ),
        const SizedBox(height: 20),
        SelectableText('Mon code : $code', style: const TextStyle(fontSize: 26)),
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
        OutlinedButton.icon(
          icon: const Icon(Icons.support_agent),
          label: const Text('Support (WhatsApp)'),
          onPressed: () => launchUrl(
              Uri.parse('https://wa.me/243992964774?text=Support%20NumbiPay%20Hub'),
              mode: LaunchMode.externalApplication),
        ),
        privacy(),
        TextButton(
          onPressed: () async {
            await widget.prefs.remove('token');
            await widget.prefs.remove('pin');
            if (context.mounted) Navigator.pop(context);
            widget.done();
          },
          child: const Text('Se déconnecter'),
        ),
      ]),
    );
  }
}
