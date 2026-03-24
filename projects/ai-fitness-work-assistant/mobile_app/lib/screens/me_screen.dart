import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/ui_states.dart';
import 'history_screen.dart';
import 'wallet_screen.dart';

class MeScreen extends StatelessWidget {
  final AppState state;
  const MeScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final session = state.session;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Me'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white12,
                  child: const Icon(Icons.person, size: 32),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(session?.userId ?? 'Rookie',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('AI Sports & Productivity', style: TextStyle(color: Colors.white54)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildMetric(context, 'Rewards earned', '\$128.50'),
            _buildMetric(context, 'Focus balance', '72% composed'),
            _buildMetric(context, 'Running distance', '31.4 km'),
            const SizedBox(height: 16),
            const Text('Wallet', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(Icons.account_balance_wallet_outlined),
                  SizedBox(width: 10),
                  Expanded(child: Text('Available balance')),
                  Text('\$256.00', style: TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _entryTile(
              context,
              icon: Icons.history_outlined,
              title: 'Full history center',
              subtitle: 'Running, workout, work, reading, and music logs',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => HistoryScreen(state: state)),
              ),
            ),
            _entryTile(
              context,
              icon: Icons.account_balance_wallet_outlined,
              title: 'Wallet details',
              subtitle: 'Transactions, reward income, and payout records',
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const WalletScreen())),
            ),
            _entryTile(
              context,
              icon: Icons.settings_outlined,
              title: 'Settings',
              subtitle: 'Permissions, notifications, and account preferences',
              onTap: () {},
            ),
            const SizedBox(height: 12),
            const Text('Activity history', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Expanded(
              child: state.activityHistory.isEmpty
                  ? const EmptyStateView(
                      title: 'No activity history',
                      subtitle: 'Complete your first scenario to unlock records.',
                    )
                  : ListView.builder(
                      itemCount: state.activityHistory.length,
                      itemBuilder: (_, index) {
                        final activity = state.activityHistory[index];
                        return ListTile(
                          tileColor: scheme.surfaceContainer,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          leading: Icon(Icons.history, color: scheme.primary),
                          title: Text('${activity.activityType} • ${activity.durationSeconds ~/ 60} min'),
                          subtitle: Text('${activity.distanceKm.toStringAsFixed(1)} km'),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: state.logout,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(BuildContext context, String label, String value) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.white54)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _entryTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) => Card(
    color: Theme.of(context).colorScheme.surfaceContainer,
    child: ListTile(
      onTap: onTap,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
    ),
  );
}
