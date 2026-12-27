import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/feeding_plan.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/apple_ui.dart';
import '../widgets/plan_tile.dart';
import '../widgets/portion_stepper.dart';
import '../widgets/soft_card.dart';

/// 喂食页：手动投喂、定时计划、设备控制。
///
/// 这一页的文案原则是「能靠控件说清就不写字」：
/// 计划区只留标题 + 添加 + 结果表，设备控制只留图标 + 名称 + 开关，
/// 所有解释性副标题都收进交互反馈里（按钮状态机、开关微动画）。
class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  int _portions = 2;

  /// 返回 true 表示投喂成功，交给按钮播放「对勾 + 粒子」。
  /// 失败时这里负责弹提示，按钮只负责复位。
  Future<bool> _feed(AppState state) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.feed(_portions);
      return true;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
      return false;
    }
  }

  Future<void> _openEditor(AppState state, {FeedingPlan? plan}) async {
    final result = await showModalBottomSheet<_PlanResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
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
    final online = state.isOnline;
    final plans = state.plans;

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          cupertino.CupertinoSliverNavigationBar(
            largeTitle: const Text('喂食'),
            border: null,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppGap.page,
              AppGap.sm,
              AppGap.page,
              120,
            ),
            sliver: SliverList.list(
              children: [
                _ManualFeedCard(
                  portions: _portions,
                  online: online,
                  feeding: state.feeding,
                  commandNote: state.commandNote,
                  onPortions: (v) => setState(() => _portions = v),
                  onFeed: () => _feed(state),
                ),

                const SizedBox(height: AppGap.xxl),

                // ---------------- 定时计划：只有结果表 + 添加 ----------------
                AppleSectionHeader(
                  title: '定时计划',
                  action: _AddAction(onTap: () => _openEditor(state)),
                ),
                AppleGroupedSection(
                  margin: EdgeInsets.zero,
                  dividerInset: AppGap.page,
                  children: plans.isEmpty
                      ? const [_EmptyPlanRow()]
                      : [
                          for (final plan in plans)
                            PlanTile(
                              plan: plan,
                              flat: true,
                              onToggle: (v) => state.togglePlan(plan, v),
                              onTap: () => _openEditor(state, plan: plan),
                            ),
                        ],
                ),

                const SizedBox(height: AppGap.xxl),

                // ---------------- 设备控制 ----------------
                const AppleSectionHeader(title: '设备控制'),
                AppleGroupedSection(
                  margin: EdgeInsets.zero,
                  dividerInset: 57,
                  children: [
                    _DrySwitchRow(state: state),
                    // 自动干燥 + 阈值滑块放在同一格里：
                    // 阈值收起时整组只剩两行，也不会留下一条悬空的分割线。
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _AutoDryRow(state: state),
                        _ThresholdReveal(
                          open: state.dryAuto,
                          child: _ThresholdRow(state: state),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 分区标题右侧的「+ 添加」：浅蓝底胶囊，比纯文字动作更明确。
class _AddAction extends StatelessWidget {
  const _AddAction({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ApplePressable(
      onTap: onTap,
      semanticsLabel: '添加定时计划',
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 13, 6),
        decoration: ShapeDecoration(
          color: scheme.primary.withValues(alpha: 0.10),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              cupertino.CupertinoIcons.plus,
              size: 14,
              color: scheme.primary,
            ),
            const SizedBox(width: 3),
            Text(
              '添加',
              style: AppText.subhead.copyWith(
                color: AppleColors.blueInk(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 无计划时的一行占位，不占整块卡片的视觉重量。
class _EmptyPlanRow extends StatelessWidget {
  const _EmptyPlanRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppGap.page, 15, AppGap.page, 15),
      child: Row(
        children: [
          Icon(
            cupertino.CupertinoIcons.clock,
            size: 17,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppGap.sm),
          Text(
            '暂无定时计划',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 手动投喂：步进器 + 一个会变形的主按钮。
class _ManualFeedCard extends StatelessWidget {
  const _ManualFeedCard({
    required this.portions,
    required this.online,
    required this.feeding,
    required this.commandNote,
    required this.onPortions,
    required this.onFeed,
  });

  final int portions;
  final bool online;
  final bool feeding;
  final String? commandNote;
  final ValueChanged<int> onPortions;
  final Future<bool> Function() onFeed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                cupertino.CupertinoIcons.bag,
                size: 17,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              Text('手动投喂', style: AppText.headline),
              const Spacer(),
              Text(
                online ? '设备在线' : '设备离线',
                style: AppText.footnote.copyWith(
                  color: online ? AppleColors.greenInk(context) : scheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppGap.lg),
          PortionStepper(
            value: portions,
            enabled: !feeding && online,
            onChanged: onPortions,
          ),
          const SizedBox(height: AppGap.lg),
          SizedBox(
            width: double.infinity,
            child: _FeedActionButton(
              label: online ? '立即喂食' : '设备离线，无法下发',
              enabled: online,
              onFeed: onFeed,
            ),
          ),
          if (commandNote != null) ...[
            const SizedBox(height: AppGap.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  cupertino.CupertinoIcons.info_circle,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    commandNote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 主按钮

enum _FeedPhase { idle, loading, success }

/// 会变形的主按钮：
/// 全宽胶囊 →（收缩）54×54 圆球 →（成功）变绿 + 一笔画出对勾 + 12 颗粒子迸发
/// →（1.1s 后）展开复位。
///
/// 粒子画在 [Clip.none] 的 Stack 里，可以溢出圆球边界。
class _FeedActionButton extends StatefulWidget {
  const _FeedActionButton({
    required this.label,
    required this.enabled,
    required this.onFeed,
  });

  final String label;
  final bool enabled;
  final Future<bool> Function() onFeed;

  @override
  State<_FeedActionButton> createState() => _FeedActionButtonState();
}

class _FeedActionButtonState extends State<_FeedActionButton>
    with TickerProviderStateMixin {
  static const double _ball = 54;
  static const Color _successGreen = Color(0xFF34C759);

  _FeedPhase _phase = _FeedPhase.idle;

  late final AnimationController _check = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );

  @override
  void dispose() {
    _check.dispose();
    _burst.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_phase != _FeedPhase.idle || !widget.enabled) return;
    services.HapticFeedback.mediumImpact();
    setState(() => _phase = _FeedPhase.loading);

    final ok = await widget.onFeed();
    if (!mounted) return;

    if (!ok) {
      setState(() => _phase = _FeedPhase.idle);
      return;
    }

    services.HapticFeedback.heavyImpact();
    final reduce = AppMotion.reduced(context);
    setState(() => _phase = _FeedPhase.success);
    if (reduce) {
      _check.value = 1;
    } else {
      _check.forward(from: 0);
      _burst.forward(from: 0);
    }

    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    _check.value = 0;
    _burst.value = 0;
    setState(() => _phase = _FeedPhase.idle);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = AppMotion.reduced(context);
    final morph = reduce ? Duration.zero : const Duration(milliseconds: 220);
    final collapsed = _phase != _FeedPhase.idle;
    final bg = _phase == _FeedPhase.success
        ? _successGreen
        : widget.enabled
            ? scheme.primary
            : scheme.primary.withValues(alpha: 0.35);

    final particles = <Color>[
      scheme.primary,
      AppPalette.creamAccent,
      _successGreen,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final full = constraints.maxWidth;
        return SizedBox(
          height: _ball,
          child: Center(
            child: ApplePressable(
              onTap: _run,
              enabled: widget.enabled,
              haptic: false,
              scale: 0.985,
              enforceMinTarget: false,
              semanticsLabel: widget.label,
              child: AnimatedContainer(
                duration: morph,
                curve: AppMotion.emphasized,
                width: collapsed ? _ball : full,
                height: _ball,
                decoration: ShapeDecoration(
                  color: bg,
                  shape: const StadiumBorder(),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    // 文案：宽度锁死在全宽，收缩时被裁掉而不是换行。
                    // 只在 idle 存在——loading / success 时整块移除，
                    // 避免文字压在对勾和粒子上。
                    if (_phase == _FeedPhase.idle)
                      Positioned.fill(
                        child: ClipRect(
                          child: OverflowBox(
                            minWidth: full,
                            maxWidth: full,
                            child: Center(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: 1),
                                duration: reduce
                                    ? Duration.zero
                                    : const Duration(milliseconds: 160),
                                curve: AppMotion.ease,
                                builder: (context, t, child) =>
                                    Opacity(opacity: t, child: child),
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  style: AppText.headline.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_phase == _FeedPhase.loading)
                      Center(
                        child: cupertino.CupertinoActivityIndicator(
                          radius: 10,
                          color: Colors.white,
                        ),
                      ),
                    if (_phase == _FeedPhase.success) ...[
                      Center(
                        child: SizedBox(
                          width: 26,
                          height: 26,
                          child: AnimatedBuilder(
                            animation: _check,
                            builder: (context, _) => CustomPaint(
                              painter: _CheckPainter(
                                progress: _check.value,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _burst,
                            builder: (context, _) => CustomPaint(
                              painter: _ParticlePainter(
                                progress: _burst.value,
                                colors: particles,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 一笔画出的白色对勾：用 PathMetrics 控制描出比例。
class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    if (t <= 0) return;

    final path = Path()
      ..moveTo(size.width * 0.16, size.height * 0.52)
      ..lineTo(size.width * 0.40, size.height * 0.74)
      ..lineTo(size.width * 0.84, size.height * 0.28);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.progress != progress || old.color != color;
}

/// 12 颗粒子向外扩散并淡出：海湾蓝 / 奶油黄 / 苹果绿轮转。
class _ParticlePainter extends CustomPainter {
  _ParticlePainter({required this.progress, required this.colors});

  final double progress;
  final List<Color> colors;

  static const int _count = 12;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;

    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1 - progress).clamp(0.0, 1.0);
    final unit = size.shortestSide;

    for (var i = 0; i < _count; i++) {
      final angle = (i / _count) * math.pi * 2 - math.pi / 2;
      // 奇偶错开半径，避免看起来像一圈齿轮
      final spread = i.isEven ? 1.0 : 0.84;
      final distance = (unit * 0.28 + unit * 0.62 * eased) * spread;
      final offset = center + Offset(math.cos(angle), math.sin(angle)) * distance;
      final radius = (2.6 - 1.3 * eased) * spread;
      canvas.drawCircle(
        offset,
        radius,
        Paint()..color = colors[i % colors.length].withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => old.progress != progress;
}

// ---------------------------------------------------------------- 设备控制

/// 分组行骨架：图标方块 + 标题 + 右侧内容。不带副标题。
class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.icon,
    required this.tint,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppGap.page,
        vertical: 11,
      ),
      child: Row(
        children: [
          Container(
            width: 29,
            height: 29,
            decoration: ShapeDecoration(
              color: tint,
              shape: AppRadius.continuous(7),
            ),
            child: Icon(icon, size: 17, color: Colors.white),
          ),
          const SizedBox(width: AppGap.md),
          Expanded(child: Text(title, style: theme.textTheme.bodyLarge)),
          if (trailing != null) ...[
            const SizedBox(width: AppGap.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _DrySwitchRow extends StatelessWidget {
  const _DrySwitchRow({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final online = state.snapshot?.online ?? false;
    final dryOn = state.snapshot?.dryOn ?? false;

    return _GroupRow(
      icon: cupertino.CupertinoIcons.wind,
      tint: scheme.secondary,
      title: '料仓干燥',
      trailing: _SpringSwitch(
        value: dryOn,
        semanticsLabel: '料仓干燥开关',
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
    );
  }
}

class _AutoDryRow extends StatelessWidget {
  const _AutoDryRow({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _GroupRow(
      icon: cupertino.CupertinoIcons.gear_alt,
      tint: Theme.of(context).colorScheme.onSurfaceVariant,
      title: '自动干燥',
      trailing: _SpringSwitch(
        value: state.dryAuto,
        semanticsLabel: '自动干燥开关',
        onChanged: state.setAutoDry,
      ),
    );
  }
}

/// 开关微动画：切换瞬间轻微弹一下 + 一圈淡光晕散开，并补一次轻震。
///
/// 光晕画在 [Clip.none] 的 Stack 里，半径只有 ~19，不会溢出卡片。
class _SpringSwitch extends StatefulWidget {
  const _SpringSwitch({
    required this.value,
    required this.onChanged,
    required this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String semanticsLabel;

  @override
  State<_SpringSwitch> createState() => _SpringSwitchState();
}

class _SpringSwitchState extends State<_SpringSwitch>
    with SingleTickerProviderStateMixin {
  /// 静止时停在 1，光晕自然消失。
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 1.14)
          .chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 34,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.14, end: 0.97)
          .chain(CurveTween(curve: Curves.easeInOut)),
      weight: 33,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 0.97, end: 1.0)
          .chain(CurveTween(curve: AppMotion.spring)),
      weight: 33,
    ),
  ]).animate(_c);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _handle(bool value) {
    services.HapticFeedback.selectionClick();
    if (!AppMotion.reduced(context)) _c.forward(from: 0);
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                painter: _HaloPainter(t: _c.value, color: scheme.primary),
              ),
            ),
          ),
        ),
        ScaleTransition(
          scale: _scale,
          child: Semantics(
            label: widget.semanticsLabel,
            child: cupertino.CupertinoSwitch(
              value: widget.value,
              // CupertinoSwitch 默认是系统绿（applyTheme 为 false），
              // 这里显式交给品牌色，和光晕保持同一色相。
              activeTrackColor: scheme.primary,
              inactiveTrackColor: scheme.surfaceContainerHigh,
              onChanged: widget.onChanged == null ? null : _handle,
            ),
          ),
        ),
      ],
    );
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.t, required this.color});

  /// 0 → 1，1 表示静止（不可见）
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * (0.42 + 0.20 * t);
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.26 * (1 - t)),
            color.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.t != t || old.color != color;
}

/// 阈值滑块的展开 / 收起：AnimatedSize 撑开高度，AnimatedOpacity 淡入。
class _ThresholdReveal extends StatelessWidget {
  const _ThresholdReveal({required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration =
        AppMotion.resolve(context, const Duration(milliseconds: 260));

    return AnimatedSize(
      duration: duration,
      curve: AppMotion.emphasized,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        opacity: open ? 1 : 0,
        duration: AppMotion.resolve(context, AppMotion.fast),
        curve: AppMotion.ease,
        child: open
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 57),
                    child: SizedBox(
                      height: AppGap.hairline,
                      child: ColoredBox(color: scheme.outlineVariant),
                    ),
                  ),
                  child,
                ],
              )
            : const SizedBox(width: double.infinity, height: 0),
      ),
    );
  }
}

class _ThresholdRow extends StatelessWidget {
  const _ThresholdRow({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppGap.page, 12, AppGap.page, 8),
      child: Column(
        children: [
          Row(
            children: [
              Text('启动阈值', style: theme.textTheme.bodyLarge),
              const Spacer(),
              Text(
                '${state.dryThreshold.toStringAsFixed(0)}%',
                style: AppText.number(theme.textTheme.bodyLarge).copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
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

/// iOS 原生感的计划编辑 Sheet：
/// 顶部 取消 / 标题 / 保存，中间系统滚轮时间选择器，下方份数与星期药丸。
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

  bool get _isEditing => widget.initial != null;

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

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => cupertino.CupertinoAlertDialog(
        title: const Text('删除这个计划？'),
        content: const Text('删除后无法恢复，设备端也不会保留这条计划。'),
        actions: [
          cupertino.CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          cupertino.CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop(const _PlanResult.delete());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 顶部动作条：取消 / 标题 / 保存
          Padding(
            padding: const EdgeInsets.fromLTRB(AppGap.sm, 0, AppGap.sm, 4),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('取消'),
                    ),
                  ),
                ),
                Text(
                  _isEditing ? '编辑计划' : '新建计划',
                  style: theme.textTheme.headlineSmall,
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _weekdays.isEmpty ? null : _save,
                      child: Text(
                        '保存',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _weekdays.isEmpty
                              ? scheme.onSurfaceVariant
                              : AppleColors.blueInk(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppGap.page,
                AppGap.lg,
                AppGap.page,
                AppGap.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 时间：系统滚轮
                  Container(
                    height: 180,
                    clipBehavior: Clip.antiAlias,
                    decoration: ShapeDecoration(
                      color: theme.brightness == Brightness.dark
                          ? AppPalette.fillDark
                          : AppPalette.fillTertiaryLight,
                      shape: AppRadius.continuous(AppRadius.xl),
                    ),
                    child: cupertino.CupertinoDatePicker(
                      mode: cupertino.CupertinoDatePickerMode.time,
                      use24hFormat: true,
                      initialDateTime: DateTime(
                        2020,
                        1,
                        1,
                        _time.hour,
                        _time.minute,
                      ),
                      onDateTimeChanged: (value) => setState(
                        () => _time = TimeOfDay(
                          hour: value.hour,
                          minute: value.minute,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppGap.xl),

                  // 份数
                  Text('每次份数', style: AppText.headline),
                  const SizedBox(height: AppGap.sm),
                  PortionStepper(
                    value: _portions,
                    onChanged: (v) => setState(() => _portions = v),
                  ),
                  const SizedBox(height: AppGap.xl),

                  // 重复
                  Row(
                    children: [
                      Text('重复', style: AppText.headline),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(() {
                          _weekdays = _weekdays.length == 7
                              ? {1}
                              : {1, 2, 3, 4, 5, 6, 7};
                        }),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: Text(_weekdays.length == 7 ? '清空' : '每天'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppGap.xs),
                  Row(
                    children: [
                      for (var day = 1; day <= 7; day++)
                        Expanded(
                          child: Center(
                            child: _DayPill(
                              label: const [
                                '一',
                                '二',
                                '三',
                                '四',
                                '五',
                                '六',
                                '日'
                              ][day - 1],
                              selected: _weekdays.contains(day),
                              onTap: () => setState(() {
                                if (_weekdays.contains(day)) {
                                  _weekdays.remove(day);
                                } else {
                                  _weekdays.add(day);
                                }
                              }),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_weekdays.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppGap.sm),
                      child: Text(
                        '至少选择一天',
                        style: AppText.footnote.copyWith(color: scheme.error),
                      ),
                    ),
                  const SizedBox(height: AppGap.xl),

                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _weekdays.isEmpty ? null : _save,
                      child: const Text('保存计划'),
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: AppGap.sm),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: _confirmDelete,
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.error,
                          minimumSize: const Size(0, 48),
                        ),
                        child: const Text('删除计划'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 星期药丸：选中实心蓝，未选中浅填充，点击带触觉。
class _DayPill extends StatelessWidget {
  const _DayPill({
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
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: selected,
      label: '周$label',
      child: ApplePressable(
        onTap: () {
          services.HapticFeedback.selectionClick();
          onTap();
        },
        haptic: false,
        enforceMinTarget: false,
        child: AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.fast),
          curve: AppMotion.ease,
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: selected
                ? scheme.primary
                : (isDark ? AppPalette.fillDark : AppPalette.fillLight),
            shape: const CircleBorder(),
          ),
          child: Text(
            label,
            style: AppText.footnote.copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
