import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import '../services/numbipay_api.dart';

const yellow = Color(0xFFF0B90B);
const ink = Color(0xFF1E2329);
const adUnit = 'ca-app-pub-3940256099942544/5224354917';

Future<bool> showReward() {
  final done = Completer<bool>();
  RewardedAd.load(
    adUnitId: adUnit,
    request: const AdRequest(),
    rewardedAdLoadCallback: RewardedAdLoadCallback(
      onAdLoaded: (ad) {
        var earned = false;
        ad.fullScreenContentCallback = FullScreenContentCallback(
          onAdDismissedFullScreenContent: (ad) {
            ad.dispose();
            done.complete(earned);
          },
          onAdFailedToShowFullScreenContent: (ad, e) {
            ad.dispose();
            done.complete(false);
          },
        );
        ad.show(onUserEarnedReward: (_, __) => earned = true);
      },
      onAdFailedToLoad: (e) => done.complete(false),
    ),
  );
  return done.future;
}

class HubWalletScreen extends StatefulWidget {
  final String userId;
  const HubWalletScreen({super.key, this.userId = 'demo_user'});

  @override
  State<HubWalletScreen> createState() => _HubState();
}

class _HubState extends State<HubWalletScreen> {
  int tab = 0, ticks = 0;
  bool busy = false;
  List market = [], posts = [];
  Map mining = {};
  String search = '', from = 'bitcoin', to = 'tether';
  double amount = 0;
  Timer? timer;

  String t(String f, String e) =>
      WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'fr' ? f : e;

  @override
  void initState() {
    super.initState();
    MobileAds.instance.initialize();
    load();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => ticks++);
      if (ticks % 60 == 0) load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void say(String s) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<dynamic> call(String path, {bool post = false}) async {
    try {
      final url = Uri.parse(path.startsWith('http') ? path : '${NumbiPayApi.baseUrl}$path');
      final r = post ? await http.post(url) : await http.get(url);
      final d = jsonDecode(r.body);
      if (r.statusCode == 200) return d;
      if (post) say('${d['error']}');
    } catch (_) {
      if (post) say(t('Connexion impossible', 'No connection'));
    }
    return null;
  }

  Future<void> load() async {
    for (final c in ['numbi', 'tcdf']) {
      final d = await call('/api/mining/$c');
      if (d != null && mounted) setState(() => mining[c] = d);
    }
    final p = await call('/api/posts');
    if (p != null && mounted) setState(() => posts = p['posts']);
    final m = await call('https://api.coingecko.com/api/v3/coins/markets?vs_currency=usd&per_page=250');
    if (m != null && mounted) setState(() => market = m);
  }

  Future<void> watch(String path) async {
    setState(() => busy = true);
    if (await showReward()) {
      if (await call(path, post: true) != null) await load();
    } else {
      say(t('Publicité non terminée', 'Ad not completed'));
    }
    if (mounted) setState(() => busy = false);
  }

  Widget action(IconData icon, String label, VoidCallback tap) => InkWell(
        onTap: tap,
        child: Column(children: [
          CircleAvatar(radius: 26, backgroundColor: yellow, child: Icon(icon, color: ink)),
          Text(label),
        ]),
      );

  List<Widget> wallet() {
    void soon() => say(t('Bientôt, après les comptes', 'Coming soon, after accounts'));
    final q = search.toLowerCase();
    return [
      Text(t('Valeur totale (démo)', 'Total value (demo)')),
      const Text('\$0.00', style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        action(Icons.north, t('Envoyer', 'Send'), soon),
        action(Icons.south, t('Recevoir', 'Receive'), soon),
        action(Icons.account_balance, t('Retrait', 'Withdraw'), soon),
        action(Icons.swap_horiz, t('Convertir', 'Convert'), () => setState(() => tab = 2)),
      ]),
      const SizedBox(height: 12),
      TextField(
        decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: t('Rechercher un token', 'Search a token')),
        onChanged: (v) => setState(() => search = v),
      ),
      for (final c in market
          .where((c) => '${c['name']} ${c['symbol']}'.toLowerCase().contains(q))
          .take(30))
        ListTile(
          leading: CircleAvatar(
              backgroundColor: Colors.transparent,
              backgroundImage: NetworkImage('${c['image']}')),
          title: Text('${c['symbol']}'.toUpperCase()),
          subtitle: Text('${c['name']}'),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('\$${c['current_price']}'),
            Text('${(c['price_change_percentage_24h'] as num?)?.toStringAsFixed(2) ?? '-'} %',
                style: TextStyle(
                    color: ((c['price_change_percentage_24h'] ?? 0) as num) < 0
                        ? Colors.red
                        : Colors.green)),
          ]),
        ),
    ];
  }

  Widget miner(String id, String name) {
    final m = mining[id] ?? {};
    var ms = ((m['ends'] ?? 0) as num).toInt() - DateTime.now().millisecondsSinceEpoch;
    final active = m['active'] == true && ms > 0;
    if (!active) ms = 0;
    final boosts = active ? (m['boosts'] ?? 0) as int : 0;
    final d = Duration(milliseconds: ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return Card(
      color: ink,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(children: [
          Text('${t('Minage', 'Mining')} $name',
              style: const TextStyle(color: Colors.white, fontSize: 18)),
          const SizedBox(height: 14),
          Stack(alignment: Alignment.center, children: [
            SizedBox(
              width: 170,
              height: 170,
              child: CircularProgressIndicator(
                  value: active ? 1 - ms / 86400000 : 0,
                  strokeWidth: 10,
                  color: yellow,
                  backgroundColor: Colors.white12),
            ),
            Column(children: [
              Text(((m['points'] ?? 0) as num).toStringAsFixed(3),
                  style: const TextStyle(color: Colors.white, fontSize: 30)),
              Text('${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}',
                  style: const TextStyle(color: yellow, fontSize: 18)),
            ]),
          ]),
          const SizedBox(height: 12),
          Text(
              active
                  ? '${(0.1 + 0.02 * boosts).toStringAsFixed(2)} /h   (base 0.10 + boost ${(0.02 * boosts).toStringAsFixed(2)})'
                  : t('Inactif : réactivez le minage', 'Inactive: restart mining'),
              style: const TextStyle(color: Colors.white70)),
          FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: ink),
              onPressed: busy || active ? null : () => watch('/api/mining/$id/start'),
              icon: const Icon(Icons.play_arrow),
              label: Text(t('Voir la pub et activer', 'Watch ad and start'))),
          FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: ink),
              onPressed: busy || !active || boosts >= 5 ? null : () => watch('/api/mining/$id/boost'),
              icon: const Icon(Icons.rocket_launch),
              label: Text('Boost $boosts/5')),
        ]),
      ),
    );
  }

  Widget picker(String value, void Function(String) set) => DropdownButton<String>(
        value: value,
        items: [
          for (final c in market)
            DropdownMenuItem(value: '${c['id']}', child: Text('${c['symbol']}'.toUpperCase()))
        ],
        onChanged: (v) => setState(() => set(v!)),
      );

  List<Widget> convert() {
    if (market.isEmpty) return [const Center(child: CircularProgressIndicator())];
    num price(String id) =>
        market.firstWhere((c) => c['id'] == id, orElse: () => {'current_price': 0})['current_price'] ?? 0;
    final result = price(to) == 0 ? 0 : amount * price(from) / price(to);
    return [
      Text(t('Convertisseur (simulation)', 'Converter (simulation)'),
          style: const TextStyle(fontSize: 20)),
      TextField(
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: t('Montant', 'Amount')),
          onChanged: (v) => amount = double.tryParse(v.replaceAll(',', '.')) ?? 0),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        picker(from, (v) => from = v),
        const Icon(Icons.arrow_forward),
        picker(to, (v) => to = v),
      ]),
      Text(result.toStringAsFixed(8),
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 30)),
    ];
  }

  List<Widget> news() => [
        if (posts.isEmpty) Text(t('Aucune publication.', 'No posts yet.')),
        for (final p in posts)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if ((p['image'] ?? '') != '')
                  Image.memory(base64Decode(p['image']), gaplessPlayback: true),
                SelectableText('${p['text']}'),
                if ((p['video'] ?? '') != '')
                  TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: p['video']));
                        say(t('Lien copié', 'Link copied'));
                      },
                      child: Text(t('Copier le lien vidéo', 'Copy video link'))),
              ]),
            ),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('NumbiPay Hub'),
        backgroundColor: yellow,
        foregroundColor: ink,
        actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (tab == 0) ...wallet(),
        if (tab == 1) ...[
          miner('numbi', 'Numbi'),
          miner('tcdf', 'tCDF'),
          Text(t('Points de test, sans valeur monétaire.', 'Test points, no monetary value.')),
        ],
        if (tab == 2) ...convert(),
        if (tab == 3) ...news(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.wallet), label: t('Portefeuille', 'Wallet')),
          NavigationDestination(icon: const Icon(Icons.bolt), label: t('Minage', 'Mining')),
          NavigationDestination(icon: const Icon(Icons.swap_horiz), label: t('Convertir', 'Convert')),
          NavigationDestination(icon: const Icon(Icons.campaign), label: t('Actualités', 'News')),
        ],
      ),
    );
  }
}
