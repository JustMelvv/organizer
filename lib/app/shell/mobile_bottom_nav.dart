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
              color: c.borderSubtle,
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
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

class _BottomNavItem extends StatefulWidget {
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
  State<_BottomNavItem> createState() => _BottomNavItemState();
}

class _BottomNavItemState extends State<_BottomNavItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selected = widget.selected;
    final iconColor = selected ? c.accentPrimary : c.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (value) {
          if (_focused != value) setState(() => _focused = value);
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  AnimatedContainer(
                    duration: AppSpacing.anim(context),
                    curve: AppSpacing.animCurve,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? c.activeFill
                          : c.bgSurface2.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(12),
                      border: _focused
                          ? Border.all(
                              color: selected ? c.textPrimary : c.accentPrimary,
                              width: selected ? 2 : 1.5,
                            )
                          : null,
                    ),
                    child: Icon(
                      selected ? widget.activeIcon : widget.icon,
                      size: 21,
                      color: iconColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(
                      fontSize: 11.0,
                      fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                      color: selected ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
