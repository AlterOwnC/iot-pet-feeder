import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 一条曲线的数据：时间点 + 数值。
class TrendPoint {
  const TrendPoint(this.time, this.value);

  final DateTime time;
  final double value;
}

/// 温湿度趋势图。
///
/// 两条线共用一张图：温度走主强调色（System Blue），湿度走青色（System Teal）。
/// 面积填充只给温度线，避免两条面积叠在一起发脏；网格是虚线发丝线，
/// 轴线全部隐藏——iOS 的图表靠留白而不是框线来分区。
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.temperature,
    required this.humidity,
    this.height = 168,
  });

  final List<TrendPoint> temperature;
  final List<TrendPoint> humidity;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (temperature.isEmpty && humidity.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            '暂无数据',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    // 两条曲线共用一个时间原点：各自以首点为零点会在横轴上错位。
    final allPoints = [...temperature, ...humidity];
    final baseMs = allPoints
        .map((p) => p.time.millisecondsSinceEpoch)
        .reduce((a, b) => a < b ? a : b);
    final lastMs = allPoints
        .map((p) => p.time.millisecondsSinceEpoch)
        .reduce((a, b) => a > b ? a : b);
    final spanSec = math.max((lastMs - baseMs) / 1000, 1.0);

    final spots = _toSpots(temperature, baseMs, spanSec);
    final humidSpots = _toSpots(humidity, baseMs, spanSec);
    final plotted = [...spots, ...humidSpots];

    final minX = plotted.map((s) => s.x).reduce(math.min);
    final maxX = plotted.map((s) => s.x).reduce(math.max);

    // Y 轴上下界对齐到「好看」步长的整倍数，首尾刻度就不会挤在一起。
    final rawMinY = plotted.map((s) => s.y).reduce(math.min);
    final rawMaxY = plotted.map((s) => s.y).reduce(math.max);
    final step = _niceStep((rawMaxY - rawMinY) / 3);
    final axisMin = (rawMinY / step).floorToDouble() * step;
    var axisMax = (rawMaxY / step).ceilToDouble() * step;
    if (axisMax - axisMin < step) axisMax = axisMin + step;

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX == minX ? minX + 1 : maxX,
          minY: axisMin,
          maxY: axisMax,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: step,
            getDrawingHorizontalLine: (value) => FlLine(
              color: scheme.outlineVariant,
              strokeWidth: 0.5,
              dashArray: const [3, 6],
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 34,
                interval: step,
                // 顶边刻度不画，避免贴边被裁一半
                maxIncluded: false,
                getTitlesWidget: (value, meta) => SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    value.toStringAsFixed(0),
                    textAlign: TextAlign.right,
                    style: AppText.number(theme.textTheme.labelSmall)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: ((maxX - minX) / 3).clamp(1, 100000),
                maxIncluded: false,
                getTitlesWidget: (value, meta) {
                  final t = DateTime.fromMillisecondsSinceEpoch(
                    baseMs + (value * 1000).round(),
                  );
                  return SideTitleWidget(
                    meta: meta,
                    space: 8,
                    child: Text(
                      _hhmm(t),
                      style: AppText.number(theme.textTheme.labelSmall)
                          .copyWith(color: scheme.onSurfaceVariant),
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              tooltipBorderRadius: BorderRadius.circular(AppRadius.sm),
              tooltipPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              getTooltipItems: (touched) => touched.map((spot) {
                final isTemp = spot.barIndex == 0;
                final unit = isTemp ? '℃' : '%';
                return LineTooltipItem(
                  '${spot.y.toStringAsFixed(1)}$unit',
                  AppText.number(theme.textTheme.labelSmall).copyWith(
                    color: scheme.onInverseSurface,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList(),
            ),
          ),
          lineBarsData: [
            _bar(
              spots: spots,
              color: scheme.primary,
              fill: true,
            ),
            _bar(
              spots: humidSpots,
              color: scheme.secondary,
              fill: false,
            ),
          ],
        ),
        duration: AppMotion.resolve(context, AppMotion.slow),
        curve: AppMotion.ease,
      ),
    );
  }

  /// 把样本点转成「相对统一时间原点」的秒数。
  ///
  /// 两个样本若落在亚像素级的同一位置，直接合并成一个点（取较新的值），
  /// 否则会在曲线末端画出一条竖直折线。
  List<FlSpot> _toSpots(
    List<TrendPoint> points,
    int baseMs,
    double spanSec,
  ) {
    if (points.isEmpty) return const [];
    final sorted = [...points]..sort((a, b) => a.time.compareTo(b.time));
    final minGap = spanSec * 0.002;
    final spots = <FlSpot>[];
    for (final p in sorted) {
      final x = (p.time.millisecondsSinceEpoch - baseMs) / 1000;
      if (spots.isNotEmpty && x - spots.last.x < minGap) {
        spots[spots.length - 1] = FlSpot(x, p.value);
      } else {
        spots.add(FlSpot(x, p.value));
      }
    }
    return spots;
  }

  /// 取一个「好看」的刻度步长：1 / 2 / 5 × 10^n。
  static double _niceStep(double raw) {
    if (!raw.isFinite || raw <= 0) return 1;
    final exponent = (math.log(raw) / math.ln10).floor();
    final magnitude = math.pow(10, exponent).toDouble();
    final normalized = raw / magnitude;
    final nice = normalized <= 1
        ? 1.0
        : normalized <= 2
            ? 2.0
            : normalized <= 5
                ? 5.0
                : 10.0;
    return nice * magnitude;
  }

  LineChartBarData _bar({
    required List<FlSpot> spots,
    required Color color,
    required bool fill,
  }) {
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      curveSmoothness: 0.28,
      preventCurveOverShooting: true,
      color: color,
      barWidth: 2,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: fill,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }

  static String _hhmm(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}';
  }
}
