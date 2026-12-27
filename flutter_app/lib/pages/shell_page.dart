import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../widgets/apple_ui.dart';
import 'feed_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'records_page.dart';

/// 应用外壳：四个 Tab + iOS 26 Liquid Glass 悬浮胶囊底栏。
///
/// 内容层是 [PageView]：左右跟手拖动、首尾橡皮筋回弹、不循环。
/// 每个 Tab 由 [_KeepAliveTab] 保活，滚动位置与局部状态跨页完整保留。
///
/// 底栏的选中态不再是「每格一块背景」，而是叠在玻璃底层、由
/// [PageController] 的浮点页码逐帧驱动的**单一滑动胶囊**：它的高度等于
/// 玻璃内容高度、宽度比格子窄 6、两端是真正的半圆，所以无论停在哪一格、
/// 或者首尾回弹把页码拉成负数，蓝底都严格内缩在玻璃胶囊内部。
class ShellPage extends StatefulWidget {
  const ShellPage({super.key, this.initialIndex = 0});

  /// 初始 Tab，默认首页。预览渲染器用它直接定格某一页。
  final int initialIndex;

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage>
    with SingleTickerProviderStateMixin {
  late int _index = widget.initialIndex;

  late final PageController _pageController =
      PageController(initialPage: widget.initialIndex);

  /// 跨页点击时页面是直接跳的，胶囊不能跟着跳，
  /// 所以给它一条独立的滑行动画：从当前视觉位置滑到目标格。
  late final AnimationController _pill = AnimationController(
    vsync: this,
    duration: _pillGlide,
  );
  double _pillFrom = 0;
  double _pillTo = 0;

  /// 胶囊的位置时钟：拖拽跟手走 [_pageController]，跨页滑行走 [_pill]。
  late final Listenable _pillClock =
      Listenable.merge([_pageController, _pill]);

  /// 本次手势按下时停在哪一页。松手落定后用它判断「是否真的换了页」：
  /// 只有换页才补一次轻震，拖回原位不震。
  int _dragFrom = 0;
  bool _dragging = false;

  /// tab-bars.md：四个常驻 Tab，图标 + 文字标签在任何状态下都保留。
  static const List<_NavItem> _items = [
    _NavItem(
      label: '首页',
      icon: cupertino.CupertinoIcons.house,
      active: cupertino.CupertinoIcons.house_fill,
    ),
    _NavItem(
      label: '喂食',
      icon: cupertino.CupertinoIcons.bag,
      active: cupertino.CupertinoIcons.bag_fill,
    ),
    _NavItem(
      label: '记录',
      icon: cupertino.CupertinoIcons.chart_bar,
      active: cupertino.CupertinoIcons.chart_bar_fill,
    ),
    _NavItem(
      label: '我的',
      icon: cupertino.CupertinoIcons.person,
      active: cupertino.CupertinoIcons.person_fill,
    ),
  ];

  @override
  void dispose() {
    _pill.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// 实时浮点页码，夹在 `[0, items.length - 1]`。
  ///
  /// 首尾橡皮筋回弹时 `page` 会越界（负数或 > 3），夹紧之后胶囊只会贴住
  /// 内缘，绝不会被拖出玻璃胶囊。首帧还没量出尺寸时退回 [_index]。
  double get _page {
    if (!_pageController.hasClients) return _index.toDouble();
    final position = _pageController.position;
    if (!position.hasViewportDimension || !position.hasContentDimensions) {
      return _index.toDouble();
    }
    final page = _pageController.page;
    if (page == null) return _index.toDouble();
    return page.clamp(0.0, (_items.length - 1).toDouble());
  }

  /// 胶囊此刻该停的浮点页位。
  ///
  /// 拖拽与相邻页滑动时实时跟随 [_pageController]；
  /// 跨页点击时由 [_pill] 接管，动画一结束就无缝落回 [_page]（两者相等）。
  double get _pillPage {
    if (_pill.isAnimating) {
      final t = AppMotion.ease.transform(_pill.value);
      return _pillFrom + (_pillTo - _pillFrom) * t;
    }
    return _page;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: PageView(
          controller: _pageController,
          // iOS 手感：首尾橡皮筋回弹、不循环。
          physics: const BouncingScrollPhysics(),
          onPageChanged: _onPageChanged,
          children: [
            _KeepAliveTab(child: HomePage(onGoFeed: () => _select(1))),
            const _KeepAliveTab(child: FeedPage()),
            const _KeepAliveTab(child: RecordsPage()),
            const _KeepAliveTab(child: ProfilePage()),
          ],
        ),
      ),
      bottomNavigationBar: _LiquidTabBar(
        index: _index,
        items: _items,
        clock: _pillClock,
        page: () => _pillPage,
        onChanged: _select,
      ),
    );
  }

  /// 只认最外层 [PageView] 自己的滚动通知（`depth == 0`），
  /// 页面内部列表的滚动会被这个判断挡掉。
  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      // 只有手指拖拽才带 dragDetails；惯性滚动不算一次新手势。
      if (notification.dragDetails != null) {
        _dragging = true;
        _dragFrom = _index;
        // 手指一碰就交还给 PageController 跟随，避免和滑行动画抢位置。
        if (_pill.isAnimating) _pill.stop();
      }
    } else if (notification is ScrollEndNotification && _dragging) {
      _dragging = false;
      if (_index != _dragFrom) {
        services.HapticFeedback.selectionClick();
      }
    }
    return false;
  }

  void _onPageChanged(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  void _select(int index) {
    if (index == _index) return;
    final from = _index;
    // 胶囊此刻真正停在哪：可能还在上一次跨页滑行的半路上。
    final visual = _pillPage;
    // 底栏图标立刻切到实心，胶囊随后滑过去 —— 和 iOS 一致。
    setState(() => _index = index);
    if (!_pageController.hasClients) return;

    _pill.stop();
    if ((index - from).abs() == 1) {
      // 相邻页：滑过去，胶囊跟着 PageController 实时走。
      _pageController.animateToPage(
        index,
        duration: AppMotion.resolve(context, _tabSwitch),
        curve: AppMotion.ease,
      );
      return;
    }

    // 跨页直达：页面直接跳过去（不闪过中间页），
    // 胶囊单独滑行 280ms 追上目标格。
    _pillFrom = visual;
    _pillTo = index.toDouble();
    if (AppMotion.reduced(context)) {
      _pill.value = 1;
    } else {
      _pill.forward(from: 0);
    }
    _pageController.jumpToPage(index);
  }

  /// 相邻 Tab 的滑动时长。比 [AppMotion.base] 稍长，胶囊滑完刚好落位。
  static const Duration _tabSwitch = Duration(milliseconds: 240);

  /// 跨页时胶囊的滑行时长。
  static const Duration _pillGlide = Duration(milliseconds: 280);
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.active,
  });

  final String label;

  /// 未选中：线性轮廓
  final IconData icon;

  /// 选中：实心填充
  final IconData active;
}

/// 悬浮胶囊底栏：毛玻璃 + 一块会滑动的真胶囊指示器 + 系统蓝。
class _LiquidTabBar extends StatelessWidget {
  const _LiquidTabBar({
    required this.index,
    required this.items,
    required this.clock,
    required this.page,
    required this.onChanged,
  });

  final int index;
  final List<_NavItem> items;

  /// 指示器的动画时钟：滚动位置或滑行动画每变一点就重建一次。
  final Listenable clock;

  /// 当前浮点页码（已夹紧）。
  final double Function() page;

  final ValueChanged<int> onChanged;

  /// 玻璃内边距：指示器与玻璃边缘之间的呼吸位。
  static const double _inset = 6;

  /// 玻璃内部的内容高度。
  static const double _contentHeight = 50;

  /// 总高 = 50 + 6×2 = 62。半径取总高的一半才是数学上完整的胶囊；
  /// 再大就会让 ContinuousRectangleBorder 的路径自交、在左右两端
  /// 出现 2px 的倒钩。
  static const double _glassRadius = (_contentHeight + _inset * 2) / 2;

  /// 指示器左右各让 3，合起来正好比格子窄 6，且落在格子中线上。
  static const double _pillGap = 6;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: SafeArea(
        top: false,
        child: AppleLiquidGlass(
          radius: _glassRadius,
          padding: const EdgeInsets.all(_inset),
          child: SizedBox(
            height: _contentHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final tabWidth = constraints.maxWidth / items.length;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // 底层：单一横向滑动的真胶囊，位置由浮点页码决定。
                    AnimatedBuilder(
                      animation: clock,
                      builder: (context, child) => Positioned(
                        left: page() * tabWidth + _pillGap / 2,
                        top: 0,
                        width: tabWidth - _pillGap,
                        height: _contentHeight,
                        child: child!,
                      ),
                      child: const _IndicatorPill(),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          _TabButton(
                            item: items[i],
                            selected: i == index,
                            onTap: () {
                              // 点击切页的唯一一次轻震。
                              services.HapticFeedback.selectionClick();
                              onChanged(i);
                            },
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 选中态的蓝底：一颗真正的胶囊（[StadiumBorder]）。
///
/// 高度等于玻璃内容高度、宽度比格子窄 6，圆角恒为高度的半径，
/// 所以它永远是被玻璃胶囊包住的一颗小胶囊，肩部不会顶到外层的弧。
class _IndicatorPill extends StatelessWidget {
  const _IndicatorPill();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.colorScheme.primary
            .withValues(alpha: isDark ? 0.22 : 0.12),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduce = AppMotion.reduced(context);
    final duration = reduce ? Duration.zero : AppMotion.fast;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;

    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: item.label,
        child: ApplePressable(
          onTap: onTap,
          haptic: false,
          enforceMinTarget: false,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: color),
                duration: duration,
                curve: AppMotion.ease,
                builder: (context, value, _) => Icon(
                  selected ? item.active : item.icon,
                  size: 22,
                  color: value ?? color,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: duration,
                curve: AppMotion.ease,
                style: AppText.caption2.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 让 [PageView] 里的页面在划走之后依然存活。
///
/// 没有它，PageView 会把离屏页面整个拆掉，回来时上下滚动位置、
/// 展开的分组、正在输入的草稿全部重置。
class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
