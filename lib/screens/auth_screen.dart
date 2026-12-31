import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/numbipay_api.dart';
import 'hub_wallet_screen.dart';

final countries =
    'Afghanistan|Afrique du Sud|Albanie|Algérie|Allemagne|Andorre|Angola|Antigua-et-Barbuda|Arabie saoudite|Argentine|Arménie|Australie|Autriche|Azerbaïdjan|Bahamas|Bahreïn|Bangladesh|Barbade|Belgique|Belize|Bénin|Bhoutan|Biélorussie|Birmanie|Bolivie|Bosnie-Herzégovine|Botswana|Brésil|Brunei|Bulgarie|Burkina Faso|Burundi|Cambodge|Cameroun|Canada|Cap-Vert|Centrafrique|Chili|Chine|Chypre|Colombie|Comores|Congo (Brazzaville)|Congo (RDC)|Corée du Nord|Corée du Sud|Costa Rica|Côte d’Ivoire|Croatie|Cuba|Danemark|Djibouti|Dominique|Égypte|Émirats arabes unis|Équateur|Érythrée|Espagne|Estonie|Eswatini|États-Unis|Éthiopie|Fidji|Finlande|France|Gabon|Gambie|Géorgie|Ghana|Grèce|Grenade|Guatemala|Guinée|Guinée-Bissau|Guinée équatoriale|Guyana|Haïti|Honduras|Hongrie|Inde|Indonésie|Irak|Iran|Irlande|Islande|Israël|Italie|Jamaïque|Japon|Jordanie|Kazakhstan|Kenya|Kirghizistan|Kiribati|Kosovo|Koweït|Laos|Lesotho|Lettonie|Liban|Liberia|Libye|Liechtenstein|Lituanie|Luxembourg|Macédoine du Nord|Madagascar|Malaisie|Malawi|Maldives|Mali|Malte|Maroc|Marshall|Maurice|Mauritanie|Mexique|Micronésie|Moldavie|Monaco|Mongolie|Monténégro|Mozambique|Namibie|Nauru|Népal|Nicaragua|Niger|Nigeria|Norvège|Nouvelle-Zélande|Oman|Ouganda|Ouzbékistan|Pakistan|Palaos|Palestine|Panama|Papouasie-Nouvelle-Guinée|Paraguay|Pays-Bas|Pérou|Philippines|Pologne|Portugal|Qatar|République dominicaine|République tchèque|Roumanie|Royaume-Uni|Russie|Rwanda|Saint-Christophe-et-Niévès|Saint-Marin|Saint-Vincent-et-les-Grenadines|Sainte-Lucie|Salomon|Salvador|Samoa|Sao Tomé-et-Principe|Sénégal|Serbie|Seychelles|Sierra Leone|Singapour|Slovaquie|Slovénie|Somalie|Soudan|Soudan du Sud|Sri Lanka|Suède|Suisse|Suriname|Syrie|Tadjikistan|Tanzanie|Tchad|Thaïlande|Timor oriental|Togo|Tonga|Trinité-et-Tobago|Tunisie|Turkménistan|Turquie|Tuvalu|Ukraine|Uruguay|Vanuatu|Vatican|Venezuela|Viêt Nam|Yémen|Zambie|Zimbabwe'
        .split('|');

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  bool register = false, busy = false;
  String country = '', birth = '';
  final email = TextEditingController();
  final password = TextEditingController();
  final again = TextEditingController();
  final name = TextEditingController();
  final ref = TextEditingController();

  void say(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime(2000),
        firstDate: DateTime(1900),
        lastDate: DateTime.now());
    if (d != null) setState(() => birth = d.toIso8601String().substring(0, 10));
  }

  Future<void> send() async {
    if (register && password.text != again.text) {
      return say('Les mots de passe sont différents');
    }
    setState(() => busy = true);
    try {
      final r = await http.post(
          Uri.parse('${NumbiPayApi.baseUrl}/api/account/${register ? 'register' : 'login'}'),
          body: jsonEncode({
            'email': email.text,
            'password': password.text,
            'name': name.text,
            'country': country,
            'birth': birth,
            'ref': ref.text,
          }));
      final d = jsonDecode(r.body);
      if (!mounted) return;
      if (r.statusCode == 200) {
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => const HubWalletScreen()));
        return;
      }
      say('${d['error']}');
    } catch (_) {
      if (mounted) say('Connexion impossible');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget field(TextEditingController c, String label, {bool hide = false}) =>
      TextField(
          controller: c,
          obscureText: hide,
          decoration: InputDecoration(labelText: label));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('NumbiPay Hub'),
            backgroundColor: const Color(0xFFF0B90B)),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          field(email, 'Gmail'),
          field(password, 'Mot de passe (8 minimum)', hide: true),
          if (register) ...[
            field(again, 'Répéter le mot de passe', hide: true),
            field(name, 'Nom complet'),
            DropdownButtonFormField<String>(
              value: country.isEmpty ? null : country,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pays'),
              items: [
                for (final c in countries)
                  DropdownMenuItem(value: c, child: Text(c))
              ],
              onChanged: (v) => setState(() => country = v ?? ''),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
                onPressed: pickDate,
                child: Text(birth.isEmpty ? 'Date de naissance' : birth)),
            field(ref, 'Code de parrainage (facultatif)'),
          ],
          const SizedBox(height: 16),
          FilledButton(
              onPressed: busy ? null : send,
              child: Text(register ? 'Créer mon compte' : 'Se connecter')),
          TextButton(
              onPressed: () => setState(() => register = !register),
              child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte')),
        ]),
      );
}
