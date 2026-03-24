import 'package:flutter/material.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Available balance'),
                SizedBox(height: 6),
                Text('\$256.00', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('Challenge rewards and payouts are tracked transparently.'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: OutlinedButton(onPressed: () {}, child: const Text('Top Up'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () {}, child: const Text('Withdraw'))),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Transactions', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          _tx('Challenge reward', '+\$36.00', 'Completed • 2h ago'),
          _tx('Challenge entry', '-\$10.00', 'Weekend Warrior'),
          _tx('Payout to bank', '-\$50.00', 'Processed • Yesterday'),
        ],
      ),
    );
  }

  Widget _tx(String title, String amount, String meta) => Card(
    child: ListTile(
      title: Text(title),
      subtitle: Text(meta),
      trailing: Text(amount, style: const TextStyle(fontWeight: FontWeight.w700)),
    ),
  );
}
