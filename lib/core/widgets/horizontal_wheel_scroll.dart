import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Horizontal scroll container supporting both drag gestures and desktop mouse
/// wheel scrolling.
///
/// Desktop mice send vertical wheel deltas ([PointerScrollEvent.scrollDelta.dy])
/// which do not scroll horizontal [SingleChildScrollView]s by default. Wrapping
/// overflowing pill/tab rows in this widget ensures users can comfortably scroll
/// tabs horizontally even in narrow desktop windows.
class HorizontalWheelScrollView extends StatefulWidget {
  const HorizontalWheelScrollView({
    super.key,
    required this.child,
    this.physics = const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    ),
    this.padding,
  });

  final Widget child;
  final ScrollPhysics physics;
  final EdgeInsetsGeometry? padding;

  @override
  State<HorizontalWheelScrollView> createState() =>
      _HorizontalWheelScrollViewState();
}

class _HorizontalWheelScrollViewState extends State<HorizontalWheelScrollView> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_controller.hasClients) return;
    final position = _controller.position;
    if (position.maxScrollExtent <= 0) return;

    final delta = event.scrollDelta.dx != 0
        ? event.scrollDelta.dx
        : event.scrollDelta.dy;
    if (delta == 0) return;

    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) {
      _controller.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: _handlePointerSignal,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        physics: widget.physics,
        padding: widget.padding,
        child: widget.child,
      ),
    );
  }
}
