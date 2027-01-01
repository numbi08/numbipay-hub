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
const langs = {'fr': 'Français', 'en': 'English', 'pt': 'Português', 'es': 'Español', 'ar': 'العربية', 'sw': 'Kiswahili', 'ln': 'Lingála', 'yo': 'Yorùbá', 'ha': 'Hausa', 'ig': 'Igbo', 'de': 'Deutsch', 'ru': 'Русский', 'hi': 'हिन्दी', 'zh-CN': '中文'};

String phoneLang() => WidgetsBinding.instance.platformDispatcher.locale.languageCode;
String t(String f, String e) => phoneLang() == 'fr' ? f : e;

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
  final String token;
  const HubWalletScreen({super.key, this.userId = 'demo_user', this.token = ''});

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
      final outside = path.startsWith('http');
      final url = Uri.parse(outside ? path : '${NumbiPayApi.baseUrl}$path');
      final h = <String, String>{if (!outside && widget.token != '') 'x-token': widget.token};
      final r = post ? await http.post(url, headers: h) : await http.get(url, headers: h);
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
    if (m is List && mounted) setState(() => market = m);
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

  String pts(String c) => ((mining[c]?['points'] ?? 0) as num).toStringAsFixed(3);

  Map? coin(String id) {
    for (final c in market) {
      if (c['id'] == id) return c;
    }
    return null;
  }

  Widget action(IconData icon, String label, VoidCallback tap) => InkWell(
        onTap: tap,
        child: Column(children: [
          CircleAvatar(radius: 26, backgroundColor: yellow, child: Icon(icon, color: ink)),
          Text(label),
        ]),
      );

  Widget row(String symbol, String name, String right, String sub) => ListTile(
        leading: CircleAvatar(
            backgroundColor: yellow,
            child: Text(symbol[0], style: const TextStyle(color: ink))),
        title: Text(symbol),
        subtitle: Text(name),
        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(right),
          Text(sub, style: const TextStyle(color: Colors.grey)),
        ]),
      );

  List<Widget> wallet() {
    void soon() => say(t('Bientôt disponible', 'Coming soon'));
    final q = search.toLowerCase();
    bool match(String s) => s.toLowerCase().contains(q);
    final none = t('Non coté', 'Not listed');
    final pi = coin('pi-network')?['current_price'];
    final local = <List<String>>[
      ['NUMBI', 'Numbi', pts('numbi'), none],
      ['tCDF', 'tCDF', pts('tcdf'), none],
      ['SDA', 'Sidra Chain', '0', none],
      ['VERI', 'VeriChat', '0', none],
      ['PI', 'Pi Network', '0', pi == null ? '...' : '\$$pi'],
      ['ITEL', 'Interlink Network', '0', none],
      ['ITELG', 'Interlink Network', '0', none],
    ];
    return [
      Text(t('Valeur totale', 'Total value')),
      const Text('\$0.00', style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        action(Icons.north, t('Envoyer', 'Send'), soon),
        action(Icons.south, t('Recevoir', 'Receive'), soon),
        action(Icons.account_balance, t('Retrait', 'Withdraw'), soon),
        action(Icons.swap_horiz, t('Convertir', 'Convert'), () => setState(() => tab = 2)),
      ]),
      TextField(
        decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: t('Rechercher un token', 'Search a token')),
        onChanged: (v) => setState(() => search = v),
      ),
      for (final r in local)
        if (match('${r[0]} ${r[1]}')) row(r[0], r[1], r[2], r[3]),
      for (final c in market
          .where((c) => c['id'] != 'pi-network' && match('${c['name']} ${c['symbol']}'))
          .take(30))
        ListTile(
          leading: CircleAvatar(
              backgroundColor: Colors.transparent,
              backgroundImage: NetworkImage('${c['image']}')),
          title: Text('${c['symbol']}'.toUpperCase()),
          subtitle: Text('${c['name']}'),
          trailing: Text('\$${c['current_price']}'),
        ),
    ];
  }

  Widget soldes() => Card(
        color: yellow,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            for (final c in [['NUMBI', 'numbi'], ['tCDF', 'tcdf']])
              Column(children: [
                Text('${t('Solde', 'Balance')} ${c[0]}'),
                Text(pts(c[1]), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              ]),
          ]),
        ),
      );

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
          Text('${t('Minage', 'Mining')} $name', style: const TextStyle(color: Colors.white, fontSize: 18)),
          const SizedBox(height: 10),
          Text('${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}',
              style: const TextStyle(color: yellow, fontSize: 32)),
          LinearProgressIndicator(value: active ? 1 - ms / 86400000 : 0, color: yellow),
          const SizedBox(height: 8),
          Text('${(active ? 0.1 + 0.02 * boosts : 0).toStringAsFixed(2)} /h',
              style: const TextStyle(color: Colors.white70)),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: ink),
              onPressed: busy || active ? null : () => watch('/api/mining/$id/start'),
              child: Text(t('Voir la pub et activer', 'Watch ad and start'))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: ink),
              onPressed: busy || !active || boosts >= 10 ? null : () => watch('/api/mining/$id/boost'),
              child: Text('Boost $boosts/10')),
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
    final a = coin(from)?['current_price'] as num?;
    final b = coin(to)?['current_price'] as num?;
    if (a == null || b == null) return [const Center(child: CircularProgressIndicator())];
    return [
      Text(t('Convertir', 'Convert'), style: const TextStyle(fontSize: 20)),
      TextField(
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: t('Montant', 'Amount')),
          onChanged: (v) => setState(() => amount = double.tryParse(v.replaceAll(',', '.')) ?? 0)),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        picker(from, (v) => from = v),
        const Icon(Icons.arrow_forward),
        picker(to, (v) => to = v),
      ]),
      Text((amount * a / b).toStringAsFixed(8),
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 30)),
    ];
  }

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
        if (tab == 1) ...[soldes(), miner('numbi', 'Numbi'), miner('tcdf', 'tCDF')],
        if (tab == 2) ...convert(),
        if (tab == 3) ...[
          if (posts.isEmpty) Text(t('Aucune publication.', 'No posts yet.')),
          for (final p in posts) PostCard(p: p),
        ],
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

class PostCard extends StatefulWidget {
  final Map p;
  const PostCard({super.key, required this.p});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  String? shown;

  Future<void> translate(String lang) async {
    try {
      final r = await http.get(Uri.https('translate.googleapis.com', '/translate_a/single',
          {'client': 'gtx', 'sl': 'auto', 'tl': lang, 'dt': 't', 'q': '${widget.p['text']}'}));
      shown = (jsonDecode(r.body)[0] as List).map((s) => s[0]).join();
    } catch (_) {
      shown = 'Traduction indisponible';
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if ((p['image'] ?? '') != '') Image.memory(base64Decode(p['image']), gaplessPlayback: true),
          SelectableText(shown ?? '${p['text']}'),
          if ((p['video'] ?? '') != '')
            TextButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: '${p['video']}')),
                child: Text(t('Copier le lien vidéo', 'Copy video link'))),
          Wrap(children: [
            TextButton.icon(
                onPressed: () => translate(langs.containsKey(phoneLang()) ? phoneLang() : 'en'),
                icon: const Icon(Icons.translate),
                label: Text(t('Traduire', 'Translate'))),
            PopupMenuButton<String>(
                onSelected: translate,
                itemBuilder: (_) =>
                    [for (final e in langs.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
                child: const Padding(padding: EdgeInsets.all(12), child: Text('🌍 ▾'))),
          ]),
        ]),
      ),
    );
  }
}
