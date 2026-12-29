import 'package:flutter/material.dart';
import '../services/numbipay_api.dart';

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
  List<dynamic> _wallets = [];
  List<dynamic> _transactions = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.getWallets(widget.userId),
        _api.getTransactions(widget.userId),
      ]);
      setState(() {
        _wallets = results[0];
        _transactions = results[1];
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _claimDemoReward() async {
    setState(() => _claiming = true);
    try {
      final res = await _api.claimReward(
        userId: widget.userId,
        token: 'tNUMBI',
        amount: 10,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Crédité : ${res['tx_id'] ?? 'OK'}')),
      );
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e')),
      );
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('NumbiPay Hub (Testnet)'),
        actions: [
          IconButton(onPressed: _loadAll, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _loadAll,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Soldes',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (_wallets.isEmpty)
                        const Text('Aucun portefeuille trouvé.')
                      else
                        ..._wallets.map((w) => Card(
                              child: ListTile(
                                title: Text('${w['token']}'),
                                subtitle: Text('Échange : ${w['exchange_balance']}'),
                                trailing: Text('Récompenses : ${w['reward_balance']}'),
                              ),
                            )),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _claiming ? null : _claimDemoReward,
                        child: Text(_claiming ? 'Envoi...' : 'Tester +10 tNUMBI'),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Historique',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (_transactions.isEmpty)
                        const Text('Aucune transaction pour le moment.')
                      else
                        ..._transactions.map((tx) => ListTile(
                              title: Text('${tx['tx_id'] ?? tx['id'] ?? 'Transaction'}'),
                              subtitle: Text('${tx['token'] ?? ''} • ${tx['amount'] ?? ''}'),
                            )),
                    ],
                  ),
                ),
    );
  }
}
