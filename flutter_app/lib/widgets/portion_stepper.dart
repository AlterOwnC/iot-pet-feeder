import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'apple_ui.dart';

/// 份数步进器：中间大号数字，两侧圆形加减。
///
/// 数字带 10g/份 的换算，让用户对"份"这个抽象单位有物理直觉。
/// 按钮 44×44、按下有轻触觉，数字切换走弹簧曲线。
class PortionStepper extends StatelessWidget {
  const PortionStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = FeedSpec.minPortionsPerFeed,
    this.max = FeedSpec.maxPortionsPerFeed,
    this.enabled = true,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduce = AppMotion.reduced(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _RoundButton(
          icon: cupertino.CupertinoIcons.minus,
          filled: false,
          enabled: enabled && value > min,
          semanticsLabel: '减少一份',
          onTap: () => onChanged(value - 1),
        ),
        Expanded(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  AnimatedSwitcher(
                    duration: reduce ? Duration.zero : AppMotion.base,
                    switchInCurve: AppMotion.spring,
                    switchOutCurve: AppMotion.ease,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.22),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Text(
                      '$value',
                      key: ValueKey(value),
                      style:
                          AppText.number(theme.textTheme.displayLarge).copyWith(
                        color: enabled
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '份',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '约 ${(value * FeedSpec.gramPerPortion).round()} g',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        _RoundButton(
          icon: cupertino.CupertinoIcons.plus,
          filled: true,
          enabled: enabled && value < max,
          semanticsLabel: '增加一份',
          onTap: () => onChanged(value + 1),
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.filled,
    required this.enabled,
    required this.onTap,
    required this.semanticsLabel,
  });

  final IconData icon;
  final bool filled;
  final bool enabled;
  final VoidCallback onTap;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = filled
        ? (enabled ? scheme.primary : scheme.surfaceContainerHigh)
        : (isDark ? AppPalette.fillDark : AppPalette.fillLight);
    final fg = filled
        ? (enabled ? scheme.onPrimary : scheme.onSurfaceVariant)
        : (enabled ? scheme.primary : scheme.onSurfaceVariant);

    return ApplePressable(
      onTap: enabled
          ? () {
              services.HapticFeedback.selectionClick();
              onTap();
            }
          : null,
      haptic: false,
      enabled: enabled,
      semanticsLabel: semanticsLabel,
      child: AnimatedOpacity(
        duration: AppMotion.resolve(context, AppMotion.fast),
        opacity: enabled ? 1 : 0.45,
        child: Container(
          width: AppGap.touchTarget,
          height: AppGap.touchTarget,
          decoration: ShapeDecoration(
            color: bg,
            shape: const CircleBorder(),
          ),
          child: Icon(icon, size: 20, color: fg),
        ),
      ),
    );
  }
}
