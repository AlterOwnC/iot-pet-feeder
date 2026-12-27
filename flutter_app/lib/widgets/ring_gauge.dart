import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 余量双环：外环料桶余量，内环水位。
///
/// 用 CustomPainter 绘制，不依赖图表库。两条弧都是圆头端点，
/// 轨道是 12% 的极浅填充——iOS 的做法是「数据用色、其余留白」，
/// 所以去掉了原来的 36 格刻度，只保留一条干净的进度环。
class RingGauge extends StatelessWidget {
  const RingGauge({
    super.key,
    required this.bowlRatio,
    required this.waterRatio,
    required this.size,
    this.centerLabel,
    this.centerValue,
    this.centerHint,
    this.dimmed = false,
  });

  /// 0..1，料桶余量占比
  final double bowlRatio;

  /// 0..1，水位占比
  final double waterRatio;

  final double size;
  final String? centerValue;
  final String? centerLabel;
  final String? centerHint;

  /// 设备离线时整体降饱和
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final reduce = AppMotion.reduced(context);

    final bowlColor = dimmed ? scheme.outline : scheme.primary;
    final waterColor = dimmed ? scheme.outlineVariant : scheme.secondary;

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: reduce ? Duration.zero : AppMotion.ring,
        curve: AppMotion.ease,
        builder: (context, t, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: _RingPainter(
                  bowl: (bowlRatio.clamp(0.0, 1.0)) * t,
                  water: (waterRatio.clamp(0.0, 1.0)) * t,
                  bowlColor: bowlColor,
                  waterColor: waterColor,
                  trackColor: scheme.surfaceContainerHigh,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (centerValue != null)
                    Text(
                      centerValue!,
                      style: AppText.number(text.displayMedium).copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  if (centerLabel != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      centerLabel!,
                      style: text.titleSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (centerHint != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      centerHint!,
                      style: text.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.bowl,
    required this.water,
    required this.bowlColor,
    required this.waterColor,
    required this.trackColor,
  });

  final double bowl;
  final double water;
  final Color bowlColor;
  final Color waterColor;
  final Color trackColor;

  static const double _start = -math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outerStroke = size.width * 0.070;
    final innerStroke = size.width * 0.046;

    final outerRadius = size.width / 2 - outerStroke / 2 - 2;
    final innerRadius = outerRadius - outerStroke / 2 - innerStroke / 2 - 10;

    // 轨道
    _arc(canvas, center, outerRadius, 1, trackColor, outerStroke);
    _arc(canvas, center, innerRadius, 1, trackColor, innerStroke);

    // 料桶
    _arc(canvas, center, outerRadius, bowl, bowlColor, outerStroke);
    // 水位
    _arc(canvas, center, innerRadius, water, waterColor, innerStroke);

    // 内环端点的小圆点，强化「液面」的观感
    if (water > 0.001) {
      final angle = _start + 2 * math.pi * water;
      final point = Offset(
        center.dx + innerRadius * math.cos(angle),
        center.dy + innerRadius * math.sin(angle),
      );
      canvas.drawCircle(
        point,
        innerStroke * 0.38,
        Paint()..color = waterColor.withValues(alpha: 0.28),
      );
    }
  }

  void _arc(
    Canvas canvas,
    Offset center,
    double radius,
    double value,
    Color color,
    double stroke,
  ) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      _start,
      2 * math.pi * value.clamp(0.0, 1.0),
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) {
    return old.bowl != bowl ||
        old.water != water ||
        old.bowlColor != bowlColor ||
        old.waterColor != waterColor ||
        old.trackColor != trackColor;
  }
}
