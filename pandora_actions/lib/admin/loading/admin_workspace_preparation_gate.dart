import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'admin_workspace_preparation_controller.dart';

/// Builds business content only after the single workspace preparation is
/// ready. Loading/error states replace the page content in place; the route and
/// shell remain unchanged.
class AdminWorkspacePreparationGate extends StatelessWidget {
  const AdminWorkspacePreparationGate({
    super.key,
    required this.preparation,
    required this.childBuilder,
  });

  final AdminWorkspacePreparation preparation;

  /// Must not be called until [AdminWorkspacePreparation.isReady] is true.
  final Widget Function() childBuilder;

  static const Key loadingKey = Key('admin-workspace-preparing');
  static const Key errorKey = Key('admin-workspace-preparation-error');
  static const Key retryKey = Key('admin-workspace-preparation-retry');

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: preparation,
    builder: (context, _) {
      if (preparation.isReady) {
        return childBuilder();
      }
      if (preparation.error != null) {
        return _PreparationError(onRetry: preparation.retry);
      }
      return const _PreparationLoading();
    },
  );
}

class _PreparationLoading extends StatelessWidget {
  const _PreparationLoading();

  @override
  Widget build(BuildContext context) => Center(
    key: AdminWorkspacePreparationGate.loadingKey,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(height: 12),
        Text('正在准备工作区', style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}

class _PreparationError extends StatelessWidget {
  const _PreparationError({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
    key: AdminWorkspacePreparationGate.errorKey,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '准备工作区失败，请稍后重试。',
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        PaperButton(
          key: AdminWorkspacePreparationGate.retryKey,
          label: '重试',
          onPressed: onRetry,
        ),
      ],
    ),
  );
}
