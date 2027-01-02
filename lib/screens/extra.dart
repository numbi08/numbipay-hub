import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'hub_wallet_screen.dart';

String pinHash(String pin) => sha256.convert(utf8.encode('numbipay:$pin')).toString();

Widget pinField(TextEditingController c, String label) => TextField(
      controller: c,
      obscureText: true,
      maxLength: 6,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label),
    );

Widget page(String title, List<Widget> children) => Scaffold(
      appBar: AppBar(title: Text(title), backgroundColor: yellow, foregroundColor: ink),
      body: ListView(padding: const EdgeInsets.all(20), children: children),
    );

class PinLock extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback open, logout;
  const PinLock(this.prefs, this.open, this.logout, {super.key});
  @override
  State<PinLock> createState() => _PinLockState();
}

class _PinLockState extends State<PinLock> {
  final pin = TextEditingController();
  String error = '';

  Future<void> check() async {
    if (pinHash(pin.text) == widget.prefs.getString('pin')) {
      await widget.prefs.remove('pin_fails');
      widget.open();
      return;
    }
    final fails = (widget.prefs.getInt('pin_fails') ?? 0) + 1;
    await widget.prefs.setInt('pin_fails', fails);
    if (fails >= 5) return widget.logout();
    if (mounted) setState(() => error = 'Code incorrect ($fails/5)');
    pin.clear();
  }

  @override
  Widget build(BuildContext context) => page('Code PIN', [
        pinField(pin, 'Code à 6 chiffres'),
        Text(error, style: const TextStyle(color: Colors.red)),
        FilledButton(onPressed: check, child: const Text('Ouvrir')),
        TextButton(onPressed: widget.logout, child: const Text('Code oublié : se reconnecter')),
      ]);
}

class Security extends StatefulWidget {
  final SharedPreferences prefs;
  const Security(this.prefs, {super.key});
  @override
  State<Security> createState() => _SecurityState();
}

class _SecurityState extends State<Security> {
  final pin = TextEditingController();
  final again = TextEditingController();
  String message = '';

  Future<void> save() async {
    if (pin.text.length != 6 || pin.text != again.text) {
      setState(() => message = 'Saisissez deux fois les mêmes 6 chiffres.');
      return;
    }
    await widget.prefs.setString('pin', pinHash(pin.text));
    await widget.prefs.remove('pin_fails');
    pin.clear();
    again.clear();
    if (mounted) setState(() => message = 'Code PIN enregistré.');
  }

  @override
  Widget build(BuildContext context) => page('Sécurité', [
        const Text('Le code PIN protège l’ouverture de l’application sur ce téléphone.'),
        pinField(pin, 'Nouveau code PIN'),
        pinField(again, 'Répéter le code PIN'),
        FilledButton(onPressed: save, child: const Text('Enregistrer le PIN')),
        Text(message),
        const Divider(),
        const Text('• Ne donnez jamais votre mot de passe ni votre PIN, même au support.\n'
            '• NumbiPay ne demande pas d’argent pour activer un compte.\n'
            '• Installez l’application uniquement depuis le lien officiel.'),
      ]);
}

class Kyc extends StatelessWidget {
  const Kyc({super.key});
  @override
  Widget build(BuildContext context) => page('Vérification KYC (option)', [
        const Icon(Icons.verified_user, size: 64, color: yellow),
        const Text('Bientôt disponible. La vérification d’identité est facultative '
            'pendant la phase de test. N’envoyez aucune pièce d’identité pour le moment.'),
      ]);
}

class WhitePaper extends StatelessWidget {
  const WhitePaper({super.key});
  static const parts = [
    ['Vision', 'NumbiPay Hub veut offrir aux Africains, d’abord en RD Congo et au Bénin, un portefeuille simple sur téléphone.'],
    ['Aujourd’hui (phase de test)', 'Compte, minage de points NUMBI et tCDF activé par publicité, parrainage, actualités et convertisseur de démonstration.'],
    ['Minage', 'Chaque session dure 24 heures. Des publicités permettent jusqu’à 10 boosts par session. Un filleul actif rapporte 5 NUMBI et 10 % de ses minages.'],
    ['Important', 'NUMBI et tCDF sont des points de test sans valeur monétaire. Aucun gain, prix ou retrait n’est garanti.'],
    ['Étapes suivantes', 'Renforcer la sécurité, ajouter la vérification KYC, puis étudier l’envoi, la réception, l’échange et le retrait, selon les lois applicables.'],
  ];
  @override
  Widget build(BuildContext context) => page('Livre blanc', [
        for (final p in parts) ...[
          Text(p[0], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Padding(padding: const EdgeInsets.only(top: 6, bottom: 18), child: Text(p[1])),
        ],
      ]);
}
