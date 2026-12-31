import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// An odometer-style number. Every character that changes rolls vertically
/// into place when [value] updates.
class RollingNumber extends StatefulWidget {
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
  State<RollingNumber> createState() => _RollingNumberState();
}

class _RollingNumberState extends State<RollingNumber> {
  bool _increasing = true;

  @override
  void didUpdateWidget(covariant RollingNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _increasing = widget.value >= oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.formatter(widget.value);
    final chars = text.runes.map(String.fromCharCode).toList();
    final style = (widget.style ?? DefaultTextStyle.of(context).style).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1.18,
    );
    final fontSize = style.fontSize ?? 16;
    final lineHeight = fontSize * 1.28;
    return Align(
      alignment: widget.alignment,
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox(
        height: lineHeight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: widget.alignment,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < chars.length; i++)
                _RollChar(
                  key: ValueKey('pos-${chars.length - i}'),
                  char: chars[i],
                  increasing: _increasing,
                  style: style,
                  duration: widget.duration,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RollChar extends StatelessWidget {
  final String char;
  final bool increasing;
  final TextStyle style;
  final Duration duration;

  const _RollChar({
    super.key,
    required this.char,
    required this.increasing,
    required this.style,
    required this.duration,
  });

  @override
  Widget build(BuildContext context) {
    final dir = increasing ? 1.0 : -1.0;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        reverseDuration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final offset = Tween<Offset>(
            begin: Offset(0, 0.85 * dir),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offset, child: child),
          );
        },
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.center,
          children: [...previousChildren, if (currentChild != null) currentChild],
        ),
        child: Text(
          char,
          key: ValueKey<String>(char),
          style: style,
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
  }
}
