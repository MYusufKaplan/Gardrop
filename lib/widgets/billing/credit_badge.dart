import 'package:flutter/material.dart';

import '../../design_system/gardrop_theme.dart';
import '../../l10n/l10n_helper.dart';

/// Calm inline cost chip shown only on credit-consuming AI actions.
class CreditCostPill extends StatelessWidget {
  final int credits;
  final bool inverted;

  const CreditCostPill({
    super.key,
    required this.credits,
    this.inverted = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = inverted
        ? Colors.white.withValues(alpha: 0.22)
        : cs.surfaceContainerHighest.withValues(alpha: 0.72);
    final fg = inverted ? cs.onSecondary : cs.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: inverted
              ? Colors.white.withValues(alpha: 0.28)
              : cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.7,
        ),
      ),
      child: Text(
        context.l10n.commonCredits(credits),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.15,
          color: fg,
        ),
      ),
    );
  }
}

/// Subtle muted-gold Plus badge for features gated to Ruella Plus.
class PlusPill extends StatelessWidget {
  final String label;

  const PlusPill({super.key, this.label = 'Plus'});

  @override
  Widget build(BuildContext context) {
    final gold = Theme.of(context).brightness == Brightness.dark
        ? GardropColors.darkGold
        : GardropColors.lightGold;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: gold.withValues(alpha: 0.48), width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: gold,
        ),
      ),
    );
  }
}
