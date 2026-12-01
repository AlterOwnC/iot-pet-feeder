import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/feeding_plan.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/plan_tile.dart';
import '../widgets/portion_stepper.dart';
import '../widgets/soft_card.dart';

/// 喂食页：手动投喂、定时计划、设备控制。
class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  int _portions = 2;

  Future<void> _feed(AppState state) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.feed(_portions);
      messenger.showSnackBar(
        SnackBar(content: Text('已投喂 $_portions 份，约 ${_portions * 10} g')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _openEditor(AppState state, {FeedingPlan? plan}) async {
    final result = await showModalBottomSheet<_PlanResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PlanEditorSheet(initial: plan),
    );
    if (result == null) return;
    if (result.deleted && plan != null) {
      await state.deletePlan(plan.id);
      return;
    }
    final draft = result.plan;
    if (draft == null) return;
    if (plan == null) {
      await state.addPlan(draft);
    } else {
      await state.updatePlan(draft);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final online = state.isOnline;
    final plans = state.plans;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppGap.page,
            AppGap.sm,
            AppGap.page,
            110,
          ),
          children: [
            Text('喂食', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 3),
            Text(
              '一份约 ${FeedSpec.gramPerPortion.toInt()} g，单次最多 '
              '${FeedSpec.maxPortionsPerFeed} 份',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppGap.xl),

            // ---------------- 手动投喂 ----------------
            SoftCard(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.ramen_dining_rounded,
                          size: 17, color: scheme.primary),
                      const SizedBox(width: 6),
                      Text('手动投喂', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      Text(
                        online ? '设备在线' : '设备离线',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: online ? AppPalette.sage600 : scheme.error,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppGap.lg),
                  PortionStepper(
                    value: _portions,
                    enabled: !state.feeding && online,
                    onChanged: (v) => setState(() => _portions = v),
                  ),
                  const SizedBox(height: AppGap.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: (state.feeding || !online)
                          ? null
                          : () => _feed(state),
                      child: state.feeding
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              online ? '立即喂食' : '设备离线，无法下发',
                            ),
                    ),
                  ),
                  if (state.commandNote != null) ...[
                    const SizedBox(height: AppGap.md),
                    Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 14, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            state.commandNote!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // ---------------- 定时计划 ----------------
            const SizedBox(height: AppGap.xl),
            SectionHeader(
              title: '定时计划',
              action: TextButton.icon(
                onPressed: () => _openEditor(state),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('新建'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            if (plans.isEmpty)
              SoftCard(
                padding: EdgeInsets.zero,
                child: EmptyState(
                  compact: true,
                  icon: Icons.schedule_rounded,
                  title: '还没有定时计划',
                  message: '建一个每天 07:30 的计划，出差时也不怕毛孩子饿肚子',
                  action: FilledButton.tonal(
                    onPressed: () => _openEditor(state),
                    child: const Text('创建计划'),
                  ),
                ),
              )
            else
              for (var i = 0; i < plans.length; i++) ...[
                PlanTile(
                  plan: plans[i],
                  onToggle: (v) => state.togglePlan(plans[i], v),
                  onTap: () => _openEditor(state, plan: plans[i]),
                ),
                if (i != plans.length - 1) const SizedBox(height: AppGap.sm),
              ],
            const SizedBox(height: AppGap.sm),
            Row(
              children: [
                Icon(Icons.lightbulb_outline_rounded,
                    size: 13, color: scheme.onSurfaceVariant),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    '计划由 App 本地执行，需要保持 App 在后台运行；'
                    '设备端暂不支持离线计划。',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),

            // ---------------- 设备控制 ----------------
            const SizedBox(height: AppGap.xl),
            const SectionHeader(title: '设备控制'),
            _DryControl(state: state),
          ],
        ),
      ),
    );
  }
}

/// 料仓干燥控制卡：开关 + 自动模式 + 阈值滑杆。
class _DryControl extends StatelessWidget {
  const _DryControl({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final snap = state.snapshot;
    final online = snap?.online ?? false;
    final dryOn = snap?.dryOn ?? false;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.air_rounded,
                  size: 20,
                  color: scheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: AppGap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('料仓干燥', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      dryOn
                          ? '运行中 · 当前湿度 ${snap?.humi?.toStringAsFixed(0) ?? '--'}%'
                          : '待机 · 当前湿度 ${snap?.humi?.toStringAsFixed(0) ?? '--'}%',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Transform.scale(
                scale: 0.86,
                child: Switch(
                  value: dryOn,
                  onChanged: online
                      ? (v) async {
                          try {
                            await state.setDry(v);
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        }
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppGap.md),
          Divider(color: scheme.outlineVariant, height: 1),
          const SizedBox(height: AppGap.md),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('自动干燥', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      '湿度高于阈值时自动开启，低于阈值 5% 后停止',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              Transform.scale(
                scale: 0.86,
                child: Switch(
                  value: state.dryAuto,
                  onChanged: state.setAutoDry,
                ),
              ),
            ],
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Column(
              children: [
                const SizedBox(height: AppGap.sm),
                Row(
                  children: [
                    Text('启动阈值', style: theme.textTheme.labelMedium),
                    const Spacer(),
                    Text(
                      '${state.dryThreshold.toStringAsFixed(0)}%',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: state.dryThreshold,
                  min: FeedSpec.minDryThreshold,
                  max: FeedSpec.maxDryThreshold,
                  divisions: 7,
                  label: '${state.dryThreshold.toStringAsFixed(0)}%',
                  onChanged: state.setDryThreshold,
                ),
              ],
            ),
            crossFadeState: state.dryAuto
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: AppMotion.base,
            sizeCurve: AppMotion.ease,
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ 计划编辑

class _PlanResult {
  const _PlanResult.save(this.plan) : deleted = false;
  const _PlanResult.delete()
      : plan = null,
        deleted = true;

  final FeedingPlan? plan;
  final bool deleted;
}

class _PlanEditorSheet extends StatefulWidget {
  const _PlanEditorSheet({this.initial});

  final FeedingPlan? initial;

  @override
  State<_PlanEditorSheet> createState() => _PlanEditorSheetState();
}

class _PlanEditorSheetState extends State<_PlanEditorSheet> {
  late TimeOfDay _time;
  late int _portions;
  late Set<int> _weekdays;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _time = TimeOfDay(
      hour: initial?.hour ?? 8,
      minute: initial?.minute ?? 0,
    );
    _portions = initial?.portions ?? 2;
    _weekdays = Set.of(initial?.weekdays ?? const {1, 2, 3, 4, 5, 6, 7});
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _time = picked);
  }

  void _save() {
    final plan = FeedingPlan(
      id: widget.initial?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      hour: _time.hour,
      minute: _time.minute,
      portions: _portions,
      weekdays: _weekdays,
      enabled: widget.initial?.enabled ?? true,
    );
    Navigator.of(context).pop(_PlanResult.save(plan));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isEditing = widget.initial != null;

    return Padding(
      padding: EdgeInsets.only(
        left: AppGap.xl,
        right: AppGap.xl,
        top: AppGap.sm,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppGap.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isEditing ? '编辑计划' : '新建计划',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppGap.lg),

          // 时间
          SoftCard(
            onTap: _pickTime,
            padding: const EdgeInsets.symmetric(
              horizontal: AppGap.lg,
              vertical: AppGap.lg,
            ),
            color: scheme.primaryContainer.withValues(alpha: 0.4),
            border: false,
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 20, color: scheme.primary),
                const SizedBox(width: AppGap.md),
                Text('投喂时间', style: theme.textTheme.titleSmall),
                const Spacer(),
                Text(
                  '${_time.hour.toString().padLeft(2, '0')}:'
                  '${_time.minute.toString().padLeft(2, '0')}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppGap.lg),

          // 份数
          Text('每次份数', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppGap.sm),
          PortionStepper(
            value: _portions,
            onChanged: (v) => setState(() => _portions = v),
          ),
          const SizedBox(height: AppGap.lg),

          // 重复
          Row(
            children: [
              Text('重复', style: theme.textTheme.titleSmall),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() {
                  _weekdays = _weekdays.length == 7 ? {1} : {1, 2, 3, 4, 5, 6, 7};
                }),
                child: Text(_weekdays.length == 7 ? '清空' : '每天'),
              ),
            ],
          ),
          const SizedBox(height: AppGap.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var day = 1; day <= 7; day++)
                _DayChip(
                  label: const ['一', '二', '三', '四', '五', '六', '日'][day - 1],
                  selected: _weekdays.contains(day),
                  onTap: () => setState(() {
                    if (_weekdays.contains(day)) {
                      _weekdays.remove(day);
                    } else {
                      _weekdays.add(day);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppGap.xl),

          Row(
            children: [
              if (isEditing)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context)
                        .pop(const _PlanResult.delete()),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                      side: BorderSide(
                        color: scheme.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Text('删除'),
                  ),
                ),
              if (isEditing) const SizedBox(width: AppGap.md),
              Expanded(
                flex: isEditing ? 2 : 1,
                child: FilledButton(
                  onPressed: _weekdays.isEmpty ? null : _save,
                  child: const Text('保存'),
                ),
              ),
            ],
          ),
          if (_weekdays.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppGap.sm),
              child: Text(
                '至少选择一天',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? scheme.primary : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
