// ignore_for_file: deprecated_member_use

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart';

import '../../core/widgets/app_brand_mark.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Custom obsidian window title bar for Windows desktop (hides native Win32 chrome).
class WindowTitleBar extends StatefulWidget {
  final bool sidebarCollapsed;
  const WindowTitleBar({super.key, this.sidebarCollapsed = false});

  static const double height = 36.0;

  @override
  State<WindowTitleBar> createState() => _WindowTitleBarState();
}

class _WindowTitleBarState extends State<WindowTitleBar> with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _syncMaximizedState();
  }

  Future<void> _syncMaximizedState() async {
    final max = await windowManager.isMaximized();
    if (mounted && max != _isMaximized) {
      setState(() => _isMaximized = max);
    }
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _isMaximized = false);
  }

  @override
  void onWindowRestore() {
    _syncMaximizedState();
  }

  Future<void> _toggleMaximize() async {
    final currentlyMax = await windowManager.isMaximized();
    if (currentlyMax) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      height: WindowTitleBar.height,
      color: c.bgSurface1,
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: AppSpacing.anim(context, AppSpacing.animStandard),
            curve: AppSpacing.animCurve,
            left: (widget.sidebarCollapsed
                    ? AppSpacing.sidebarCollapsedWidth
                    : AppSpacing.sidebarWidth) -
                1,
            right: 0,
            bottom: 0,
            child: ColoredBox(
              color: c.borderSubtle,
              child: const SizedBox(height: 1),
            ),
          ),
          Row(
            children: <Widget>[
              const SizedBox(width: 12),
              const AppBrandMark(size: 16),
              const SizedBox(width: 8),
              Text(
                'Organizer',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.textSecondary,
                ),
              ),
              Expanded(
                child: DragToMoveArea(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onDoubleTap: _toggleMaximize,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              _WindowCaptionBtn(
                tooltip: 'Свернуть',
                icon: Icons.remove_rounded,
                iconSize: 15,
                onTap: () => windowManager.minimize(),
              ),
              _WindowCaptionBtn(
                tooltip: _isMaximized ? 'Восстановить' : 'Развернуть',
                icon: _isMaximized
                    ? Icons.filter_none_rounded
                    : Icons.crop_square_rounded,
                iconSize: 12.5,
                onTap: _toggleMaximize,
              ),
              _WindowCaptionBtn(
                tooltip: 'Закрыть',
                icon: Icons.close_rounded,
                iconSize: 15,
                isClose: true,
                onTap: () => windowManager.close(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WindowCaptionBtn extends StatefulWidget {
  final String tooltip;
  final IconData icon;
  final double iconSize;
  final bool isClose;
  final VoidCallback onTap;

  const _WindowCaptionBtn({
    required this.tooltip,
    required this.icon,
    required this.iconSize,
    required this.onTap,
    this.isClose = false,
  });

  @override
  State<_WindowCaptionBtn> createState() => _WindowCaptionBtnState();
}

class _WindowCaptionBtnState extends State<_WindowCaptionBtn> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = _hovered
        ? (widget.isClose ? const Color(0xFFC42B1C) : c.hoverFill)
        : Colors.transparent;
    final fg = _hovered
        ? (widget.isClose ? Colors.white : c.textPrimary)
        : c.textSecondary;

    return Semantics(
      button: true,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        waitDuration: const Duration(milliseconds: 500),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: Container(
              width: 44,
              height: WindowTitleBar.height,
              color: bg,
              alignment: Alignment.center,
              child: Icon(widget.icon, size: widget.iconSize, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}
