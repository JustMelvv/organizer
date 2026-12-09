import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [WidgetsFlutterBinding] that supports proportional logical UI scaling
/// at the [RenderView] and pointer-input boundary so overlays, popups,
/// tooltips, and drag targets stay aligned with visual coordinates.
class ScaledWidgetsFlutterBinding extends WidgetsFlutterBinding {
  static double _scale = 1.0;
  bool _insideScaledPointerEvent = false;

  static double get scale => _scale;

  static WidgetsBinding ensureInitialized() {
    try {
      return WidgetsBinding.instance;
    } catch (_) {
      ScaledWidgetsFlutterBinding();
      return WidgetsBinding.instance;
    }
  }

  static void setScale(double value) {
    final clamped = value.clamp(0.85, 1.25).toDouble();
    if ((_scale - clamped).abs() < 0.001) return;
    _scale = clamped;
    if (WidgetsBinding.instance is ScaledWidgetsFlutterBinding) {
      (WidgetsBinding.instance as ScaledWidgetsFlutterBinding)
          .handleMetricsChanged();
    }
  }

  @override
  ViewConfiguration createViewConfigurationFor(RenderView renderView) {
    final ui.FlutterView view = renderView.flutterView;
    final physicalConstraints = BoxConstraints.fromViewConstraints(
      view.physicalConstraints,
    );
    final effectiveDpr = view.devicePixelRatio * _scale;
    return ViewConfiguration(
      physicalConstraints: physicalConstraints,
      logicalConstraints: physicalConstraints / effectiveDpr,
      devicePixelRatio: effectiveDpr,
    );
  }

  @override
  void handlePointerEvent(PointerEvent event) {
    if (_scale == 1.0) {
      super.handlePointerEvent(event);
      return;
    }
    final scaledEvent = event.transformed(
      Matrix4.diagonal3Values(1.0 / _scale, 1.0 / _scale, 1.0),
    );
    _insideScaledPointerEvent = true;
    try {
      super.handlePointerEvent(scaledEvent);
    } finally {
      _insideScaledPointerEvent = false;
    }
  }

  @override
  void hitTestInView(HitTestResult result, Offset position, int viewId) {
    final adjusted =
        (_scale == 1.0 || _insideScaledPointerEvent) ? position : position / _scale;
    super.hitTestInView(result, adjusted, viewId);
  }
}
