import 'package:flutter/material.dart';

class AppStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AppStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: scheme.primary),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class LoadingStateView extends StatelessWidget {
  final String label;
  const LoadingStateView({super.key, this.label = 'Loading...'});

  @override
  Widget build(BuildContext context) {
    return AppStateView(
      icon: Icons.autorenew,
      title: 'Loading',
      subtitle: label,
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateView({
    super.key,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return AppStateView(
      icon: Icons.inbox_outlined,
      title: title,
      subtitle: subtitle,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}

class ErrorStateView extends StatelessWidget {
  final String subtitle;
  final VoidCallback? onRetry;
  const ErrorStateView({super.key, required this.subtitle, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return AppStateView(
      icon: Icons.error_outline,
      title: 'Something went wrong',
      subtitle: subtitle,
      actionLabel: onRetry != null ? 'Retry' : null,
      onAction: onRetry,
    );
  }
}

class PermissionStateView extends StatelessWidget {
  final String permissionName;
  final VoidCallback? onGrant;
  const PermissionStateView({
    super.key,
    required this.permissionName,
    this.onGrant,
  });

  @override
  Widget build(BuildContext context) {
    return AppStateView(
      icon: Icons.privacy_tip_outlined,
      title: '$permissionName permission required',
      subtitle: 'Please enable access to continue this feature.',
      actionLabel: onGrant != null ? 'Enable' : null,
      onAction: onGrant,
    );
  }
}
