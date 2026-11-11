import 'package:flutter/material.dart';

import '../types/weight_mt.dart';

class WeightText extends StatelessWidget {
  const WeightText(
    this.weight, {
    super.key,
    this.style,
    this.textAlign = TextAlign.right,
    this.semanticLabel,
  });

  final WeightMt? weight;
  final TextStyle? style;
  final TextAlign textAlign;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        semanticLabel ??
        'weight: ${weight == null ? 'unknown' : weight!.format()}',
    child: Text(
      weight?.format() ?? '—',
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (style ?? Theme.of(context).textTheme.bodyMedium)?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
