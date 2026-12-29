import 'package:flutter/material.dart';
import '../services/numbipay_api.dart';

const gold = Color(0xFFD4AF37);
const dark = Color(0xFF14213D);

class HubWalletScreen extends StatefulWidget {
  final String userId;
  const HubWalletScreen({super.key, this.userId = 'demo_user'});

  @override
  State<HubWalletScreen> createState() => _HubWalletScreenState();
}

class _HubWalletScreenState extends State<HubWalletScreen> {
  final _api = NumbiPayApi();
  bool _loading = true;
  bool _claiming = false;
  String? _error;
  List _wallets = [];
  List _history = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final w = await _api.getWallets(widget.userId);
      final h = await _api.getTransactions(widget.userId);
      if (!mounted) return;
      setState(() {
        _wallets = w;
        _history = h;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Connexion impossible. Réessayez.';
        _loading = false;
      });
    }
  }

  Future<void> _claim() async {
    setState(() => _claiming = true);
    String message = '+10 tNUMBI ajoutés';
    try {
      await _api.claimReward(userId: widget.userId, token: 'tNUMBI', amount: 10);
      await _load();
    } catch (e) {
      message = 'Échec, réessayez.';
    }
    if (!mounted) return;
    setState(() => _claiming = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  num _n(dynamic v) => v is num ? v : 0;

  Widget _walletCard(dynamic w) {
    final total = _n(w['reward_balance']) + _n(w['exchange_balance']);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [dark, Color(0xFF2B4570)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${w['token']}', style: const TextStyle(color: gold, fontSize: 16)),
          const SizedBox(height: 6),
          Text('$total',
              style: const TextStyle(
                  color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(
              'Récompenses : ${w['reward_balance']}   •   Échange : ${w['exchange_balance']}',
              style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 10),
        child: Text(text,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: dark,
        foregroundColor: Colors.white,
        title: const Text('NumbiPay Hub'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  _title('Mes soldes'),
                  for (final w in _wallets) _walletCard(w),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: dark,
                        padding: const EdgeInsets.all(16)),
                    onPressed: _claiming ? null : _claim,
                    icon: const Icon(Icons.card_giftcard),
                    label: Text(_claiming ? 'Envoi...' : 'Recevoir 10 tNUMBI'),
                  ),
                  _title('Historique'),
                  if (_history.isEmpty) const Text('Aucune transaction.'),
                  for (final tx in _history)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.south_west, color: Colors.green),
                        title: Text('Récompense ${tx['token']}'),
                        subtitle: Text('${tx['created_at'] ?? ''}'),
                        trailing: Text('+${tx['amount']}',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  const SizedBox(height: 20),
                  const Text('Version de démonstration : soldes sans valeur réelle.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
    );
  }
}
