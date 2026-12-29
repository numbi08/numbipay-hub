import 'package:flutter/material.dart';
import 'screens/hub_wallet_screen.dart';

void main() {
  runApp(const NumbiPayHubApp());
}

class NumbiPayHubApp extends StatelessWidget {
  const NumbiPayHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NumbiPay Hub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD4AF37)),
        useMaterial3: true,
      ),
      home: const HubWalletScreen(userId: 'demo_user'),
    );
  }
}
