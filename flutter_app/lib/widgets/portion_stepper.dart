import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 份数步进器：中间大号数字，两侧圆形加减。
///
/// 数字带 10g/份 的换算，让用户对"份"这个抽象单位有物理直觉。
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

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _RoundButton(
          icon: Icons.remove_rounded,
          filled: false,
          enabled: enabled && value > min,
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
                    duration: AppMotion.fast,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.25),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Text(
                      '$value',
                      key: ValueKey(value),
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: enabled ? scheme.onSurface : scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        _RoundButton(
          icon: Icons.add_rounded,
          filled: true,
          enabled: enabled && value < max,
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
  });

  final IconData icon;
  final bool filled;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = filled
        ? (enabled
            ? scheme.primaryContainer
            : scheme.surfaceContainerHigh)
        : scheme.surfaceContainerLowest;
    final fg = filled
        ? (enabled ? scheme.onPrimaryContainer : scheme.onSurfaceVariant)
        : (enabled ? scheme.onSurfaceVariant : scheme.outline);

    return Semantics(
      button: true,
      child: InkWell(
        onTap: enabled ? onTap : null,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: filled ? null : Border.all(color: scheme.outlineVariant),
          ),
          child: Icon(icon, size: 22, color: fg),
        ),
      ),
    );
  }
}
