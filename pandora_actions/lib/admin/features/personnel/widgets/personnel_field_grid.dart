import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Stable label/value alignment shared by personnel and contract panes.
class PersonnelFieldGridRow extends StatelessWidget {
  const PersonnelFieldGridRow({
    super.key,
    required this.label,
    required this.child,
    this.readOnly = false,
  });
  final String label;
  final Widget child;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final colors = AppTheme.colors(context);
    return Container(
      foregroundDecoration: readOnly && colors.isAdminLight
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.hairline)),
            )
          : null,
      padding: const EdgeInsets.only(bottom: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 28),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96 * scale,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(label, style: AppTheme.text(context).nav),
              ),
            ),
            Expanded(
              child: readOnly
                  ? Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: child,
                    )
                  : child,
            ),
          ],
        ),
      ),
    );
  }
}
