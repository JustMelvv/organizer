import 'package:material_ui/material_ui.dart';

/// Structured grid where every row fills 100% of the available width.
/// If the final row has fewer items than [columns], those items expand evenly
/// to match the exact rectangle of the rows above.
class BalancedCardGrid extends StatelessWidget {
  final List<Widget> children;
  final int columns;
  final double spacing;
  final double runSpacing;

  const BalancedCardGrid({
    super.key,
    required this.children,
    required this.columns,
    this.spacing = 10,
    this.runSpacing = 10,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final cols = columns < 1 ? 1 : columns;
    final rows = <Widget>[];

    for (var i = 0; i < children.length; i += cols) {
      final end = (i + cols).clamp(0, children.length);
      final rowItems = children.sublist(i, end);
      if (i > 0) {
        rows.add(SizedBox(height: runSpacing));
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var j = 0; j < rowItems.length; j++) ...<Widget>[
                if (j > 0) SizedBox(width: spacing),
                Expanded(child: rowItems[j]),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
