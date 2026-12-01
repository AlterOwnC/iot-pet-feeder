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
/// 两条线共用一张图：温度走主色（暖橙），湿度走辅助色（水绿），
/// 面积填充只在温度线上，避免两条面积叠在一起发脏。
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

    final spots = _toSpots(temperature);
    final humidSpots = _toSpots(humidity);
    final all = [...spots, ...humidSpots];
    final minX = all.map((s) => s.x).reduce((a, b) => a < b ? a : b);
    final maxX = all.map((s) => s.x).reduce((a, b) => a > b ? a : b);
    final minY = all.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final maxY = all.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    final pad = ((maxY - minY) * 0.25).clamp(1.5, 12.0);

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX == minX ? minX + 1 : maxX,
          minY: minY - pad,
          maxY: maxY + pad,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: ((maxY - minY) / 3).clamp(0.5, 100),
            getDrawingHorizontalLine: (value) => FlLine(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
              strokeWidth: 1,
              dashArray: const [4, 5],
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
                interval: ((maxY - minY) / 3).clamp(0.5, 100),
                getTitlesWidget: (value, meta) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    value.toStringAsFixed(0),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: ((maxX - minX) / 3).clamp(1, 100000),
                getTitlesWidget: (value, meta) {
                  final t = DateTime.fromMillisecondsSinceEpoch(
                    (value * 1000).round(),
                  );
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _hhmm(t),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) =>
                  scheme.inverseSurface.withValues(alpha: 0.92),
              tooltipBorderRadius: BorderRadius.circular(AppRadius.sm),
              tooltipPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              getTooltipItems: (touched) => touched.map((spot) {
                final isTemp = spot.barIndex == 0;
                final unit = isTemp ? '℃' : '%';
                return LineTooltipItem(
                  '${spot.y.toStringAsFixed(1)}$unit',
                  TextStyle(
                    color: scheme.onInverseSurface,
                    fontSize: 12,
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
        duration: AppMotion.slow,
        curve: AppMotion.ease,
      ),
    );
  }

  List<FlSpot> _toSpots(List<TrendPoint> points) {
    if (points.isEmpty) return const [];
    final base = points.first.time.millisecondsSinceEpoch / 1000;
    return points
        .map((p) => FlSpot(
              p.time.millisecondsSinceEpoch / 1000 - base,
              p.value,
            ))
        .toList();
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
      barWidth: 2.4,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: fill,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.22),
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
