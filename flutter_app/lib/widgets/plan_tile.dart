import 'package:material_ui/material_ui.dart';

import '../models/feeding_plan.dart';
import '../theme/tokens.dart';
import 'soft_card.dart';

/// 一条定时计划：左侧大号时间，中间份数与重复规则，右侧开关。
class PlanTile extends StatelessWidget {
  const PlanTile({
    super.key,
    required this.plan,
    required this.onToggle,
    required this.onTap,
  });

  final FeedingPlan plan;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dim = !plan.enabled;

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      color: dim
          ? scheme.surfaceContainerLow
          : scheme.surfaceContainerLowest,
      child: Row(
        children: [
          AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: dim ? 0.45 : 1,
            child: Container(
              width: 4,
              height: 34,
              decoration: BoxDecoration(
                color: plan.enabled ? scheme.primary : scheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(width: AppGap.md),
          AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: dim ? 0.45 : 1,
            child: Text(
              plan.timeLabel,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(width: AppGap.md),
          Expanded(
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: dim ? 0.5 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${plan.portions} 份 · '
                    '${(plan.portions * FeedSpec.gramPerPortion).round()} g',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    plan.repeatLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Transform.scale(
            scale: 0.86,
            child: Switch(value: plan.enabled, onChanged: onToggle),
          ),
        ],
      ),
    );
  }
}
