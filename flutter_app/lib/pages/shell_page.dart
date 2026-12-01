import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'feed_page.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'records_page.dart';

/// 应用外壳：四个 Tab + 自定义底部导航。
class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _index = 0;

  static const _items = [
    _NavItem(icon: Icons.home_outlined, active: Icons.home_rounded, label: '首页'),
    _NavItem(
      icon: Icons.ramen_dining_outlined,
      active: Icons.ramen_dining_rounded,
      label: '喂食',
    ),
    _NavItem(
      icon: Icons.insights_outlined,
      active: Icons.insights_rounded,
      label: '记录',
    ),
    _NavItem(
      icon: Icons.person_outline_rounded,
      active: Icons.person_rounded,
      label: '我的',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: [
          HomePage(onGoFeed: () => setState(() => _index = 1)),
          const FeedPage(),
          const RecordsPage(),
          const ProfilePage(),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        index: _index,
        items: _items,
        onChanged: (i) => setState(() => _index = i),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.active,
    required this.label,
  });

  final IconData icon;
  final IconData active;
  final String label;
}

/// 悬浮胶囊导航条。选中项展开成带文字的药丸，未选中只留图标。
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.items,
    required this.onChanged,
  });

  final int index;
  final List<_NavItem> items;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppGap.page,
        0,
        AppGap.page,
        AppGap.md,
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: AppPalette.ember900.withValues(alpha: 0.07),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _BarButton(
                    item: items[i],
                    selected: i == index,
                    onTap: () => onChanged(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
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
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Center(
          child: AnimatedContainer(
            duration: AppMotion.base,
            curve: AppMotion.ease,
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 14 : 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primaryContainer.withValues(alpha: 0.65)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(selected ? item.active : item.icon, size: 22, color: color),
                AnimatedSize(
                  duration: AppMotion.base,
                  curve: AppMotion.ease,
                  child: selected
                      ? Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(
                            item.label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
