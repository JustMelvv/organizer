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
  final VoidCallback? onTitleTap;
  final Widget? titleLeading;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
    this.onTitleTap,
    this.titleLeading,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final hPad = AppSpacing.pagePadding(!isMobile);

    return Container(
      padding: EdgeInsets.fromLTRB(
        isMobile ? AppSpacing.sm : hPad,
        isMobile ? AppSpacing.sm : AppSpacing.lg,
        hPad,
        isMobile ? AppSpacing.sm : AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: c.bgCanvas,
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Row(
        children: <Widget>[
          if (onBack != null && isMobile) ...<Widget>[
            AppIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Назад',
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              onPressed: onBack!,
            ),
            const SizedBox(width: AppSpacing.sm),
          ] else if (isMobile &&
              Scaffold.maybeOf(context)?.hasDrawer == true) ...<Widget>[
            AppIconButton(
              icon: Icons.menu_rounded,
              tooltip: 'Меню',
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (onTitleTap != null)
                  Semantics(
                    button: true,
                    hint: 'Выбрать раздел',
                    child: InkWell(
                      onTap: onTitleTap,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusControl,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (titleLeading != null) ...<Widget>[
                              titleLeading!,
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.screenTitle(c)
                                    .copyWith(fontSize: isMobile ? 18.0 : null),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: c.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Semantics(
                    header: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (titleLeading != null) ...<Widget>[
                          titleLeading!,
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.screenTitle(c)
                                .copyWith(fontSize: isMobile ? 18.0 : null),
                          ),
                        ),
                      ],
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
