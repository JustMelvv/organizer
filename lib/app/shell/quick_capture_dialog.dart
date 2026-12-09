import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/date/local_date.dart';
import '../../core/widgets/widgets.dart';
import '../../features/tasks/domain/task_models.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Compact floating Quick Capture dialog (`Ctrl+Alt+Space`, `Ctrl+N`, tray, or mobile FAB).
/// Closes immediately on `Enter` (task created) or `Esc`.
Future<void> showQuickCaptureDialog(
  BuildContext context, {
  LocalDate? defaultScheduledDate,
  String? defaultAreaId,
  String? defaultProjectId,
}) {
  final isLight = context.colors.isLight;
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: isLight ? 0.35 : 0.72),
    builder: (ctx) => _QuickCaptureDialog(
      defaultScheduledDate: defaultScheduledDate,
      defaultAreaId: defaultAreaId,
      defaultProjectId: defaultProjectId,
    ),
  );
}

class _QuickCaptureDialog extends StatelessWidget {
  final LocalDate? defaultScheduledDate;
  final String? defaultAreaId;
  final String? defaultProjectId;

  const _QuickCaptureDialog({
    this.defaultScheduledDate,
    this.defaultAreaId,
    this.defaultProjectId,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              Navigator.of(context).pop();
              return null;
            },
          ),
        },
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: isMobile
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 16)
              : const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints:
                BoxConstraints(maxWidth: isMobile ? double.infinity : 580),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.bgSurface1,
                borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
                border: Border.all(color: c.borderStrong, width: 1),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: c.isLight ? 0.14 : 0.65),
                    blurRadius: 32,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'Быстрая задача',
                        style: AppTypography.sectionTitle(c).copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Enter — создать · Esc — закрыть',
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11,
                          color: c.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  QuickCaptureInput(
                    autofocus: true,
                    hintText: 'Название, дата, время, #тег, @проект',
                    submitLabel: 'Создать',
                    defaultStatus: TaskStatus.todo,
                    defaultScheduledDate: defaultScheduledDate,
                    defaultAreaId: defaultAreaId,
                    defaultProjectId: defaultProjectId,
                    onCreated: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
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
