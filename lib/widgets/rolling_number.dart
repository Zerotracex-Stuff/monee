import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// A tabular-figure money/number label.
///
/// This used to run one [AnimatedSwitcher] per character with slide + fade
/// transitions for every amount on screen. On a list of transactions that
/// meant hundreds of controllers ticking on each state change. The figure now
/// renders as a single text run with tabular numerals, so columns of numbers
/// stay aligned and never trigger extra animation work. The constructor stays
/// source-compatible with existing call sites.
class RollingNumber extends StatelessWidget {
  final double value;
  final String Function(double value) formatter;
  final TextStyle? style;
  final Duration duration;
  final AlignmentGeometry alignment;

  const RollingNumber({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
    this.duration = const Duration(milliseconds: 520),
    this.alignment = Alignment.centerLeft,
  });

  @override
  Widget build(BuildContext context) {
    final effective = (style ?? DefaultTextStyle.of(context).style).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1.18,
    );
    return Align(
      alignment: alignment,
      widthFactor: 1,
      heightFactor: 1,
      child: Text(
        formatter(value),
        style: effective,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}
