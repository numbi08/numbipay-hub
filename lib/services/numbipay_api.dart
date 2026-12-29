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
    return _decodeMap(res);
  }

  Future<List<dynamic>> getWallets(String userId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/api/wallets/$userId'),
      headers: _headers,
    );
    final decoded = jsonDecode(res.body);
    if (res.statusCode >= 400) {
      throw Exception(decoded['error'] ?? 'Erreur wallets (${res.statusCode})');
    }
    if (decoded is List) return decoded;
    if (decoded is Map && decoded['wallets'] is List) return decoded['wallets'];
    return [];
  }

  Future<List<dynamic>> getTransactions(String userId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/api/transactions/$userId'),
      headers: _headers,
    );
    final decoded = jsonDecode(res.body);
    if (res.statusCode >= 400) {
      throw Exception(
        decoded['error'] ?? 'Erreur transactions (${res.statusCode})',
      );
    }
    if (decoded is List) return decoded;
    if (decoded is Map && decoded['transactions'] is List) {
      return decoded['transactions'];
    }
    return [];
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
    return _decodeMap(res);
  }

  Map<String, dynamic> _decodeMap(http.Response res) {
    final decoded = jsonDecode(res.body);
    if (res.statusCode >= 400) {
      throw Exception(
        decoded is Map && decoded['error'] != null
            ? decoded['error'].toString()
            : 'Erreur HTTP ${res.statusCode}',
      );
    }
    return decoded is Map<String, dynamic> ? decoded : {'data': decoded};
  }
}
