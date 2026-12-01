import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../module_registry.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Pure Black / Graphite bottom navigation bar for Android / narrow viewports.
class MobileBottomNav extends StatelessWidget {
  final int currentBranchIndex;
  final ValueChanged<int> onSelectBranch;

  const MobileBottomNav({
    super.key,
    required this.currentBranchIndex,
    required this.onSelectBranch,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          color: c.bgSurface1,
          border: Border(
            top: BorderSide(
              color: c.borderSubtle.withValues(alpha: 0.75),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: <Widget>[
                for (final module in AppModuleRegistry.allModules)
                  Expanded(
                    child: _BottomNavItem(
                      icon: module.icon,
                      activeIcon: module.activeIcon,
                      label: module.label,
                      selected: currentBranchIndex == module.branchIndex,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSelectBranch(module.branchIndex);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final iconColor = selected ? c.accentPrimary : c.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedContainer(
              duration: AppSpacing.anim(context),
              curve: AppSpacing.animCurve,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: selected
                    ? c.accentPrimary.withValues(alpha: 0.14)
                    : c.accentPrimary.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected
                      ? c.accentPrimary.withValues(alpha: 0.32)
                      : c.accentPrimary.withValues(alpha: 0),
                  width: 1,
                ),
              ),
              child: Icon(selected ? activeIcon : icon, size: 21, color: iconColor),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 11.0,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
