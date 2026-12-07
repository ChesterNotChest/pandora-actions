import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'admin_web_font_registry.dart';

/// Minimal first-frame surface while `web-fonts.json` is being read.
///
/// It is intentionally not the login page: no route or business widget may be
/// built until [AdminWebFontManifest] is available. A failed manifest load is
/// explicit and retryable; it never reports readiness.
class AdminFontManifestBootstrap extends StatelessWidget {
  const AdminFontManifestBootstrap({
    super.key,
    required this.onRetry,
    this.error,
  });

  final VoidCallback onRetry;
  final Object? error;

  static const Key loadingKey = Key('admin-font-manifest-loading');
  static const Key errorKey = Key('admin-font-manifest-error');
  static const Key retryKey = Key('admin-font-manifest-retry');

  @override
  Widget build(BuildContext context) {
    final failed = error != null;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              key: failed ? errorKey : loadingKey,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (failed) ...[
                  Text(
                    '登录暂时不可用，请稍后重试。',
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  PaperButton(
                    key: retryKey,
                    label: '重试',
                    onPressed: onRetry,
                  ),
                ] else ...[
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '请稍候',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-Web VM/test fallback: primary family only, no admin shard fallbacks.
///
/// The real Web entrypoint always loads the versioned `web-fonts.json`; this
/// keeps widget tests and non-Web callers deterministic without faking a
/// registered full font.
AdminWebFontManifest primaryOnlyAdminWebFontManifest() => AdminWebFontManifest(
  schemaVersion: 2,
  sourceSha256: 'non-web',
  fallbackBaseUrl: '',
  primaryPath: '',
  primaryFamily: 'NotoSansSC',
  shards: const <String, String>{},
  shardFamilies: const <String, String>{},
  shardRanges: const <String, dynamic>{},
  candidateMap: const <String, dynamic>{},
  budgets: const <String, dynamic>{},
  baseUri: Uri.base,
);
