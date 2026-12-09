import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_colors.dart';

/// Holds the active accent preset selected in Settings.
class AccentPresetNotifier extends Notifier<AccentPreset> {
  @override
  AccentPreset build() => AccentPreset.monochrome;

  void setPreset(AccentPreset preset) {
    state = preset;
  }
}

final accentPresetProvider =
    NotifierProvider<AccentPresetNotifier, AccentPreset>(
  AccentPresetNotifier.new,
);
