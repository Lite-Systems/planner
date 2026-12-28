import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';

/// One labelled amount. It opens something only when [onTap] is set.
class AmountTile {
  const AmountTile({
    required this.id,
    required this.label,
    required this.amount,
    this.color,
    this.onTap,
  });

  final String id;
  final String label;

  /// Already formatted, so hidden amounts stay hidden.
  final String amount;
  final Color? color;
  final VoidCallback? onTap;
}

/// Amounts side by side while they fit; narrow panes and large text stack
/// them instead of cutting them off. Tiles in a row share one height.
class AmountTiles extends StatelessWidget {
  const AmountTiles({
    super.key,
    required this.tiles,
    required this.keyPrefix,
    this.minTileWidth = 140,
  });

  final List<AmountTile> tiles;
  final String keyPrefix;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 10.0;
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final fits = ((constraints.maxWidth + gap) / (minTileWidth * scale + gap))
          .floor();
      // Four tiles go 4, 2 or 1 in a row; three on one line and one below
      // would look like a mistake.
      final columns = fits >= tiles.length
          ? tiles.length
          : fits >= 2 && tiles.length.isEven
          ? 2
          : 1;
      return Column(
        children: [
          for (var i = 0; i < tiles.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) const SizedBox(width: gap),
                      Expanded(child: _tile(context, tiles[j])),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _tile(BuildContext context, AmountTile tile) {
    final content = Container(
      key: ValueKey('$keyPrefix-${tile.id}'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tile.label, style: AppText.bodySecondary(context)),
              ),
              if (tile.onTap != null)
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 13,
                  color: AppColors.secondaryLabel(context),
                ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tile.amount,
              // Measured on one line, or the row leaves room for two.
              softWrap: false,
              maxLines: 1,
              textDirection: TextDirection.ltr,
              style: AppText.amount(
                context,
                tile.color ?? AppColors.label.resolveFrom(context),
              ).copyWith(fontSize: 19),
            ),
          ),
        ],
      ),
    );
    if (tile.onTap == null) return content;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: tile.onTap,
      child: content,
    );
  }
}
