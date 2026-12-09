import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';

/// Graphite text field with crisp 1px/1.5px border transition on focus,
/// optional inline validation error, and optional clear button.
class AppInput extends StatefulWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;
  final String? labelText;
  final String? errorText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool showClearButton;
  final VoidCallback? onCleared;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool autofocus;
  final bool readOnly;
  final bool compact;
  final bool obscureText;

  const AppInput({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText,
    this.labelText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.showClearButton = false,
    this.onCleared,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.keyboardType,
    this.maxLines = 1,
    this.autofocus = false,
    this.readOnly = false,
    this.compact = false,
    this.obscureText = false,
  });

  @override
  State<AppInput> createState() => _AppInputState();
}

class _AppInputState extends State<AppInput> {
  FocusNode? _ownedFocusNode;
  bool _focused = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _effectiveFocusNode.addListener(_onFocusChange);
    widget.controller?.addListener(_onControllerChanged);
    _focused = _effectiveFocusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant AppInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)?.removeListener(_onFocusChange);
      _effectiveFocusNode.addListener(_onFocusChange);
      _focused = _effectiveFocusNode.hasFocus;
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onControllerChanged);
      widget.controller?.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onControllerChanged);
    _effectiveFocusNode.removeListener(_onFocusChange);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() => _focused = _effectiveFocusNode.hasFocus);
    }
  }

  void _onControllerChanged() {
    if (widget.showClearButton && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final singleLineHeight = widget.compact
        ? (isMobile ? AppSpacing.controlHeightSmMobile : AppSpacing.controlHeightSm)
        : (isMobile
            ? AppSpacing.inputHeightMdMobile
            : AppSpacing.controlHeightMd);
    final isSingleLine = widget.obscureText || widget.maxLines == 1;
    final fontSize = widget.compact ? 13.0 : (isMobile ? 15.0 : 14.0);
    final hintFontSize = widget.compact ? 12.5 : (isMobile ? 14.5 : 14.0);
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final canClear = widget.showClearButton &&
        !widget.readOnly &&
        (widget.controller?.text.isNotEmpty ?? false);

    final textStyle = AppTypography.tabular(
      AppTypography.bodyDesktop(c).copyWith(
        fontSize: fontSize,
        height: isSingleLine ? 1.25 : 1.35,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    );
    final hintStyle = AppTypography.bodyDesktop(c).copyWith(
      fontSize: hintFontSize,
      height: isSingleLine ? 1.25 : 1.35,
      leadingDistribution: TextLeadingDistribution.even,
      color: c.textMuted,
    );

    final textField = TextField(
      controller: widget.controller,
      focusNode: _effectiveFocusNode,
      autofocus: widget.autofocus,
      readOnly: widget.readOnly,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType,
      maxLines: isSingleLine ? 1 : widget.maxLines,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: widget.textInputAction,
      textAlignVertical:
          isSingleLine ? TextAlignVertical.center : TextAlignVertical.top,
      cursorColor: c.accentPrimary,
      style: textStyle,
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        contentPadding: EdgeInsets.zero,
        hintText: widget.hintText,
        hintStyle: hintStyle,
      ),
    );

    final Widget? effectiveSuffix = widget.suffixIcon ??
        (canClear
            ? Semantics(
                button: true,
                label: 'Очистить',
                child: Tooltip(
                  message: 'Очистить',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      widget.controller?.clear();
                      widget.onChanged?.call('');
                      widget.onCleared?.call();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                ),
              )
            : null);

    final Widget innerContent = isSingleLine
        ? GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (!widget.readOnly) {
                _effectiveFocusNode.requestFocus();
              }
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                if (widget.prefixIcon != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 10, right: 6),
                    child: Center(child: widget.prefixIcon),
                  )
                else
                  const SizedBox(width: 12),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 3.0),
                      child: textField,
                    ),
                  ),
                ),
                if (effectiveSuffix != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, right: 8),
                    child: Center(child: effectiveSuffix),
                  )
                else
                  const SizedBox(width: 12),
              ],
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: textField,
          );

    final field = AnimatedContainer(
      duration: AppSpacing.anim(context),
      curve: AppSpacing.animCurve,
      constraints:
          isSingleLine ? BoxConstraints(minHeight: singleLineHeight) : null,
      padding: isSingleLine ? const EdgeInsets.symmetric(vertical: 2) : null,
      alignment: isSingleLine ? Alignment.center : null,
      decoration: BoxDecoration(
        color: c.controlSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(
          color: hasError
              ? c.semanticDanger
              : (_focused ? c.accentPrimary : c.borderSubtle),
          width: (hasError || _focused) ? 1.5 : 1,
        ),
      ),
      child: innerContent,
    );

    final result = (widget.labelText == null && !hasError)
        ? field
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.labelText != null) ...<Widget>[
                Text(widget.labelText!, style: AppTypography.meta(c)),
                const SizedBox(height: 6),
              ],
              field,
              if (hasError) ...<Widget>[
                const SizedBox(height: 4),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.error_outline_rounded,
                      size: 13,
                      color: c.semanticDanger,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        widget.errorText!,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11.5,
                          color: c.semanticDanger,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );

    return Semantics(
      container: true,
      label: widget.labelText == null ? widget.hintText : null,
      hint: hasError ? 'Ошибка: ${widget.errorText}' : null,
      child: result,
    );
  }
}
