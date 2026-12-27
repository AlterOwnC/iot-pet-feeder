import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../models/feeding_plan.dart';
import '../theme/tokens.dart';
import 'apple_ui.dart';
import 'soft_card.dart';

/// 一条定时计划：左侧大号时间，中间份数换算，右侧 Cupertino 开关。
///
/// iOS 列表行规格：时间用 Title2 等宽数字，说明用 Footnote 次级灰，
/// 开关是系统 CupertinoSwitch（蓝色轨道），关闭时整行降到 45% 不透明度，
/// 但开关本身保持可辨识，随时能重新打开。
///
/// [flat] 为 true 时不再自带卡片外壳，用于嵌进 [AppleGroupedSection] 分组容器。
class PlanTile extends StatelessWidget {
  const PlanTile({
    super.key,
    required this.plan,
    required this.onToggle,
    required this.onTap,
    this.flat = false,
  });

  final FeedingPlan plan;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  /// 去掉卡片外壳，作为分组容器内的一行
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dim = !plan.enabled;

    final row = Row(
      children: [
        Expanded(
          child: AnimatedOpacity(
            duration: AppMotion.resolve(context, AppMotion.fast),
            opacity: dim ? 0.45 : 1,
            child: Row(
              children: [
                Text(
                  plan.timeLabel,
                  style: AppText.number(theme.textTheme.displaySmall)
                      .copyWith(letterSpacing: 0.5),
                ),
                const SizedBox(width: AppGap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${plan.portions} 份 · '
                        '${(plan.portions * FeedSpec.gramPerPortion).round()} g',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        plan.repeatLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppGap.sm),
        Semantics(
          label: '${plan.timeLabel} 计划开关',
          child: cupertino.CupertinoSwitch(
            value: plan.enabled,
            // 显式取品牌色：CupertinoSwitch 默认是系统绿，会和海湾蓝打架。
            activeTrackColor: scheme.primary,
            inactiveTrackColor: scheme.surfaceContainerHigh,
            onChanged: (value) {
              services.HapticFeedback.selectionClick();
              onToggle(value);
            },
          ),
        ),
      ],
    );

    if (flat) {
      return ApplePressable(
        onTap: onTap,
        enforceMinTarget: false,
        semanticsLabel: '${plan.timeLabel} 定时计划',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 9, 12, 9),
          child: row,
        ),
      );
    }

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
      color: dim ? scheme.surfaceContainerLow : scheme.surface,
      child: row,
    );
  }
}
