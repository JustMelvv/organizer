import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import 'app_controls.dart';

/// Consistent screen header with mobile drawer trigger, optional back button,
/// and unified horizontal gutter alignment.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final hPad = AppSpacing.pagePadding(!isMobile);

    return Container(
      padding: EdgeInsets.fromLTRB(
        hPad,
        isMobile ? AppSpacing.md : AppSpacing.lg,
        hPad,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: c.bgCanvas,
        border: Border(
          bottom: BorderSide(
            color: c.borderSubtle,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          if (onBack != null && isMobile) ...<Widget>[
            AppIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Назад',
              onPressed: onBack!,
            ),
            const SizedBox(width: AppSpacing.md),
          ] else if (isMobile &&
              Scaffold.maybeOf(context)?.hasDrawer == true) ...<Widget>[
            AppIconButton(
              icon: Icons.menu_rounded,
              tooltip: 'Меню',
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.screenTitle(c).copyWith(
                    fontSize: isMobile ? 18.0 : null,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}
