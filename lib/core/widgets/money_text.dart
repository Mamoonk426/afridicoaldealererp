import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../types/pkr_amount.dart';

enum MoneyTone { neutral, automatic, credit, debit }

class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.tone = MoneyTone.neutral,
    this.style,
    this.textAlign = TextAlign.right,
    this.semanticLabel,
    this.showPositiveSign = true,
  });

  final PkrAmount? amount;
  final MoneyTone tone;
  final TextStyle? style;
  final TextAlign textAlign;
  final String? semanticLabel;
  final bool showPositiveSign;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    final isCredit =
        tone == MoneyTone.credit ||
        (tone == MoneyTone.automatic && (amount?.isPositive ?? false));
    final isDebit =
        tone == MoneyTone.debit ||
        (tone == MoneyTone.automatic && (amount?.isNegative ?? false));
    final color = isCredit
        ? tokens.semantic.success
        : isDebit
        ? tokens.semantic.error
        : tokens.semantic.text;
    final prefix =
        amount != null &&
            amount!.isPositive &&
            showPositiveSign &&
            tone != MoneyTone.neutral
        ? '+'
        : '';
    final value = amount == null ? '—' : '$prefix${amount!.format()}';
    final meaning = isCredit
        ? 'credit'
        : isDebit
        ? 'debit'
        : 'amount';
    return Semantics(
      label: semanticLabel ?? '$meaning: ${amount == null ? 'unknown' : value}',
      child: Text(
        value,
        textAlign: textAlign,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: (style ?? Theme.of(context).textTheme.bodyMedium)?.copyWith(
          color: style?.color ?? color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
