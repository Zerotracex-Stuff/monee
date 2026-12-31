import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// -----------------------------------------------------------------------------
// Donut chart
// -----------------------------------------------------------------------------

class DonutDatum {
  final String label;
  final double value;
  final Color color;

  const DonutDatum({required this.label, required this.value, required this.color});
}

class DonutChart extends StatelessWidget {
  final List<DonutDatum> data;
  final double size;
  final double strokeWidth;
  final Widget? center;
  final Color trackColor;
  final int? highlightedIndex;

  const DonutChart({
    super.key,
    required this.data,
    this.size = 200,
    this.strokeWidth = 22,
    this.center,
    required this.trackColor,
    this.highlightedIndex,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _DonutPainter(
              data: data,
              strokeWidth: strokeWidth,
              trackColor: trackColor,
              highlightedIndex: highlightedIndex,
            ),
          ),
          if (center != null) Padding(padding: EdgeInsets.all(size * 0.2), child: center),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DonutDatum> data;
  final double strokeWidth;
  final Color trackColor;
  final int? highlightedIndex;

  _DonutPainter({
    required this.data,
    required this.strokeWidth,
    required this.trackColor,
    this.highlightedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth - 8) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);

    var total = 0.0;
    for (final d in data) {
      if (d.value > 0) total += d.value;
    }
    if (total <= 0) return;

    var start = -math.pi / 2;
    for (var i = 0; i < data.length; i++) {
      final d = data[i];
      if (d.value <= 0) continue;
      final sweep = (d.value / total) * math.pi * 2;
      final isHot = highlightedIndex == i;
      final gap = math.min(0.045, sweep * 0.22);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isHot ? strokeWidth + 6 : strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = d.color;
      if (isHot) {
        paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      }
      canvas.drawArc(rect, start + gap / 2, math.max(0, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.highlightedIndex != highlightedIndex;
}

// -----------------------------------------------------------------------------
// Cash flow line chart
// -----------------------------------------------------------------------------

class CashFlowChart extends StatelessWidget {
  final List<double> income;
  final List<double> expense;
  final List<String> labels;
  final double height;
  final bool showIncome;
  final bool showExpense;

  const CashFlowChart({
    super.key,
    required this.income,
    required this.expense,
    required this.labels,
    this.height = 190,
    this.showIncome = true,
    this.showExpense = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _CashFlowPainter(
          income: income,
          expense: expense,
          labels: labels,
          gridColor: scheme.onSurfaceVariant.withValues(alpha: 0.16),
          labelStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
          incomeColor: MoneeColors.mint,
          expenseColor: MoneeColors.pink,
          showIncome: showIncome,
          showExpense: showExpense,
        ),
      ),
    );
  }
}

class _CashFlowPainter extends CustomPainter {
  final List<double> income;
  final List<double> expense;
  final List<String> labels;
  final Color gridColor;
  final TextStyle labelStyle;
  final Color incomeColor;
  final Color expenseColor;
  final bool showIncome;
  final bool showExpense;

  _CashFlowPainter({
    required this.income,
    required this.expense,
    required this.labels,
    required this.gridColor,
    required this.labelStyle,
    required this.incomeColor,
    required this.expenseColor,
    required this.showIncome,
    required this.showExpense,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final n = math.max(income.length, expense.length);
    if (n == 0) return;
    final bottomPad = 24.0;
    final topPad = 8.0;
    final chartH = size.height - bottomPad - topPad;
    final chartW = size.width;

    var maxValue = 0.0;
    for (final v in income) {
      if (showIncome && v > maxValue) maxValue = v;
    }
    for (final v in expense) {
      if (showExpense && v > maxValue) maxValue = v;
    }
    if (maxValue <= 0) maxValue = 1;
    maxValue *= 1.15;

    // Grid
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + chartH * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(chartW, y), gridPaint);
    }

    double xFor(int i) => n == 1 ? chartW / 2 : (i / (n - 1)) * chartW;
    double yFor(double v) => topPad + chartH - (v / maxValue) * chartH;

    List<Offset> pointsOf(List<double> values) {
      final pts = <Offset>[];
      for (var i = 0; i < n; i++) {
        final v = i < values.length ? values[i] : 0.0;
        pts.add(Offset(xFor(i), yFor(v)));
      }
      return pts;
    }

    void drawSeries(List<double> values, Color color) {
      final pts = pointsOf(values);
      if (pts.isEmpty) return;
      final line = _smoothPath(pts);
      final area = Path.from(line)
        ..lineTo(pts.last.dx, topPad + chartH)
        ..lineTo(pts.first.dx, topPad + chartH)
        ..close();
      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, topPad, chartW, chartH));
      canvas.drawPath(area, areaPaint);

      final linePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color;
      canvas.drawPath(line, linePaint);

      // End dot with halo.
      final last = pts.last;
      canvas.drawCircle(last, 7, Paint()..color = color.withValues(alpha: 0.22));
      canvas.drawCircle(last, 3.6, Paint()..color = color);
    }

    if (showExpense) drawSeries(expense, expenseColor);
    if (showIncome) drawSeries(income, incomeColor);

    // X labels.
    final step = math.max(1, (n / 5).ceil());
    for (var i = 0; i < n; i++) {
      if (i % step != 0 && i != n - 1) continue;
      final text = i < labels.length ? labels[i] : '';
      if (text.isEmpty) continue;
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      var dx = xFor(i) - tp.width / 2;
      dx = dx.clamp(0.0, math.max(0.0, chartW - tp.width));
      tp.paint(canvas, Offset(dx, size.height - bottomPad + 8));
    }
  }

  Path _smoothPath(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final p0 = pts[i - 1];
      final p1 = pts[i];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _CashFlowPainter oldDelegate) =>
      oldDelegate.income != income ||
      oldDelegate.expense != expense ||
      oldDelegate.labels != labels ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.showIncome != showIncome ||
      oldDelegate.showExpense != showExpense;
}

// -----------------------------------------------------------------------------
// Sparkline
// -----------------------------------------------------------------------------

class Sparkline extends StatelessWidget {
  final List<double> values;
  final Color color;
  final double height;
  final double strokeWidth;

  const Sparkline({
    super.key,
    required this.values,
    required this.color,
    this.height = 56,
    this.strokeWidth = 2.4,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(values: values, color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final double strokeWidth;

  _SparklinePainter({required this.values, required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    var minV = values.first;
    var maxV = values.first;
    for (final v in values) {
      if (v < minV) minV = v;
      if (v > maxV) maxV = v;
    }
    final span = (maxV - minV).abs() < 0.0001 ? 1.0 : maxV - minV;
    final pts = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final y = size.height - 4 - ((values[i] - minV) / span) * (size.height - 8);
      pts.add(Offset(x, y));
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final p0 = pts[i - 1];
      final p1 = pts[i];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.32), color.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    final last = pts.last;
    canvas.drawCircle(last, 5.5, Paint()..color = color.withValues(alpha: 0.22));
    canvas.drawCircle(last, 2.8, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

// -----------------------------------------------------------------------------
// Bars
// -----------------------------------------------------------------------------

class SpendingBarChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final Color color;
  final double height;
  final int? highlightIndex;

  const SpendingBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    this.height = 170,
    this.highlightIndex,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarPainter(
          values: values,
          labels: labels,
          color: color,
          highlightIndex: highlightIndex,
          trackColor: scheme.onSurfaceVariant.withValues(alpha: 0.10),
          labelStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
          highlightLabelStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final Color color;
  final int? highlightIndex;
  final Color trackColor;
  final TextStyle labelStyle;
  final TextStyle highlightLabelStyle;

  _BarPainter({
    required this.values,
    required this.labels,
    required this.color,
    required this.highlightIndex,
    required this.trackColor,
    required this.labelStyle,
    required this.highlightLabelStyle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final bottomPad = 22.0;
    final topPad = 8.0;
    final chartH = size.height - bottomPad - topPad;
    var maxV = 0.0;
    for (final v in values) {
      if (v > maxV) maxV = v;
    }
    if (maxV <= 0) maxV = 1;

    final slot = size.width / values.length;
    final barW = (slot * 0.52).clamp(3.0, 26.0);
    var hot = highlightIndex;
    if (hot == null) {
      hot = 0;
      for (var i = 0; i < values.length; i++) {
        if (values[i] > values[hot!]) hot = i;
      }
    }
    final step = math.max(1, (values.length / 6).ceil());

    for (var i = 0; i < values.length; i++) {
      final cx = slot * i + slot / 2;
      final left = cx - barW / 2;
      final radius = Radius.circular(barW / 2);
      final track = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, topPad, barW, chartH),
        radius,
      );
      canvas.drawRRect(track, Paint()..color = trackColor);
      final h = math.max(3.0, (values[i] / maxV) * chartH);
      final barRect = Rect.fromLTWH(left, topPad + chartH - h, barW, h);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: i == hot
              ? [color, color.withValues(alpha: 0.65)]
              : [color.withValues(alpha: 0.75), color.withValues(alpha: 0.35)],
        ).createShader(barRect);
      canvas.drawRRect(RRect.fromRectAndRadius(barRect, radius), paint);

      if (i % step == 0 || i == values.length - 1 || i == highlightIndex) {
        final text = i < labels.length ? labels[i] : '';
        if (text.isEmpty) continue;
        final tp = TextPainter(
          text: TextSpan(text: text, style: i == hot || i == highlightIndex ? highlightLabelStyle : labelStyle),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, size.height - bottomPad + 6));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.labels != labels ||
      oldDelegate.color != color ||
      oldDelegate.highlightIndex != highlightIndex ||
      oldDelegate.trackColor != trackColor;
}

// -----------------------------------------------------------------------------
// Progress widgets
// -----------------------------------------------------------------------------

class MoneeProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  final Color? trackColor;
  final Gradient? gradient;

  const MoneeProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.trackColor,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final target = value.isFinite ? value.clamp(0.0, 1.0).toDouble() : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target),
      duration: const Duration(milliseconds: 720),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(Radii.pill),
          child: Container(
            height: height,
            width: double.infinity,
            color: trackColor ?? color.withValues(alpha: context.isDark ? 0.14 : 0.12),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: animated,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: gradient == null ? color : null,
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class MoneeRingProgress extends StatelessWidget {
  final double progress;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color? trackColor;
  final Widget? child;
  final Gradient? gradient;

  const MoneeRingProgress({
    super.key,
    required this.progress,
    this.size = 110,
    this.strokeWidth = 10,
    required this.color,
    this.trackColor,
    this.child,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final target = progress.isFinite ? progress.clamp(0.0, 1.0).toDouble() : 0.0;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: target),
        duration: const Duration(milliseconds: 820),
        curve: Curves.easeOutCubic,
        builder: (context, animated, _) {
          return CustomPaint(
            painter: _RingPainter(
              progress: animated,
              strokeWidth: strokeWidth,
              color: color,
              trackColor: trackColor ?? color.withValues(alpha: context.isDark ? 0.14 : 0.12),
              gradient: gradient,
            ),
            child: Center(child: child),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color color;
  final Color trackColor;
  final Gradient? gradient;

  _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.color,
    required this.trackColor,
    this.gradient,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = trackColor,
    );
    if (progress <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    if (gradient != null) {
      paint.shader = SweepGradient(
        colors: [
          Color.lerp(gradient!.colors.first, color, 0.3)!,
          gradient!.colors.last,
        ],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    } else {
      paint.color = color;
    }
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.gradient != gradient;
}

// -----------------------------------------------------------------------------
// Spending heatmap
// -----------------------------------------------------------------------------

class SpendingHeatmap extends StatelessWidget {
  final Map<DateTime, double> dailySpend;
  final int weeks;
  final String Function(double) formatAmount;
  final Color color;
  final DateTime? endDate;

  const SpendingHeatmap({
    super.key,
    required this.dailySpend,
    required this.formatAmount,
    required this.color,
    this.weeks = 16,
    this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    final now = endDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Last column ends on the Saturday of the current week.
    final weekEnd = today.add(Duration(days: 6 - today.weekday % 7));
    final start = weekEnd.subtract(Duration(days: weeks * 7 - 1));
    var maxSpend = 0.0;
    dailySpend.forEach((_, v) {
      if (v > maxSpend) maxSpend = v;
    });
    if (maxSpend <= 0) maxSpend = 1;
    final base = context.isDark ? Colors.white.withValues(alpha: 0.055) : Colors.black.withValues(alpha: 0.05);
    final scheme = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 5.0;
        const labelWidth = 22.0;
        final cell = ((constraints.maxWidth - labelWidth - gap * (weeks - 1)) / weeks).clamp(10.0, 22.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: labelWidth,
              child: Column(
                children: [
                  for (var d = 0; d < 7; d++)
                    SizedBox(
                      height: cell + gap,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          d == 1 ? 'M' : (d == 3 ? 'W' : (d == 5 ? 'F' : '')),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (var w = 0; w < weeks; w++)
              Padding(
                padding: EdgeInsets.only(right: gap),
                child: Column(
                  children: [
                    for (var d = 0; d < 7; d++)
                      Builder(
                        builder: (context) {
                          final date = start.add(Duration(days: w * 7 + d));
                          final future = date.isAfter(today);
                          final key = DateTime(date.year, date.month, date.day);
                          final spend = dailySpend[key] ?? 0;
                          final intensity = spend <= 0 ? 0.0 : (spend / maxSpend).clamp(0.0, 1.0);
                          final cellColor = spend <= 0 ? base : color.withValues(alpha: 0.18 + 0.82 * intensity);
                          return Tooltip(
                            message: future
                                ? ''
                                : '${date.month}/${date.day} · ${spend > 0 ? formatAmount(spend) : 'No spending'}',
                            waitDuration: const Duration(milliseconds: 350),
                            child: Container(
                              width: cell,
                              height: cell,
                              margin: EdgeInsets.only(bottom: gap),
                              decoration: BoxDecoration(
                                color: future ? Colors.transparent : cellColor,
                                borderRadius: BorderRadius.circular(math.max(3, cell * 0.26)),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
