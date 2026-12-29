import 'dart:convert';
import 'package:http/http.dart' as http;

class NumbiPayApi {
  static const String baseUrl =
      'https://numbipay-api.ndaypasteurnumbi11.workers.dev';

  static const Map<String, String> _headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'User-Agent': 'NumbiPayHub-Flutter/1.0',
  };

  Future> getHealth() async {
    final res = await http.get(
      Uri.parse('$baseUrl/api/health'),
      headers: _headers,
    );
    return _decode(res);
  }

  Future<List<dynamic>> getCurrencies() async {
    final res = await http.get(
      Uri.parse('$baseUrl/api/currencies'),
      headers: _headers,
    );
    final data = _decode(res);
    return (data['currencies'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getWallets(String userId) async {
    final uri = Uri.parse('$baseUrl/api/wallet').replace(
      queryParameters: {'user_id': userId},
    );
    final res = await http.get(uri, headers: _headers);
    final data = _decode(res);
    return (data['wallets'] as List<dynamic>? ?? []);
  }

  Future<List<dynamic>> getTransactions(String userId) async {
    final uri = Uri.parse('$baseUrl/api/transactions').replace(
      queryParameters: {'user_id': userId},
    );
    final res = await http.get(uri, headers: _headers);
    final data = _decode(res);
    return (data['transactions'] as List<dynamic>? ?? []);
  }

  Future> claimReward({
    required String userId,
    required String token,
    required num amount,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/rewards/claim'),
      headers: _headers,
      body: jsonEncode({
        'user_id': userId,
        'token': token,
        'amount': amount,
      }),
    );
    return _decode(res);
  }

  Map<String, dynamic> _decode(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}
