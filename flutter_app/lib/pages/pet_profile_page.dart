import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/apple_ui.dart';

/// 宠物档案：名字、品种、体重、生日。全部存本机。
///
/// iOS 表单版式：折叠大标题 + 顶部身份卡 + InsetGrouped 表单，
/// 保存放在导航栏右侧（苹果蓝文字按钮），生日走系统滚轮弹窗。
class PetProfilePage extends StatefulWidget {
  const PetProfilePage({super.key});

  @override
  State<PetProfilePage> createState() => _PetProfilePageState();
}

class _PetProfilePageState extends State<PetProfilePage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _breedCtrl;
  late final TextEditingController _weightCtrl;
  DateTime? _birth;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    _nameCtrl = TextEditingController(text: state.petName);
    _breedCtrl = TextEditingController(text: state.petBreed);
    _weightCtrl = TextEditingController(text: state.petWeight.toString());
    _birth = state.petBirth;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _breedCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBirth() async {
    final now = DateTime.now();
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _BirthPickerSheet(
        initial: _birth ?? DateTime(now.year - 1, now.month, now.day),
        firstDate: DateTime(now.year - 20),
        lastDate: now,
      ),
    );
    if (picked == null) return;
    setState(() => _birth = picked);
  }

  Future<void> _save() async {
    services.HapticFeedback.lightImpact();
    final state = AppScope.read(context);
    final weight = double.tryParse(_weightCtrl.text.trim()) ?? state.petWeight;
    await state.savePet(
      name: _nameCtrl.text.trim().isEmpty ? '毛孩子' : _nameCtrl.text.trim(),
      breed: _breedCtrl.text.trim(),
      weight: weight,
      birth: _birth,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = _nameCtrl.text.trim();

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          cupertino.CupertinoSliverNavigationBar(
            largeTitle: const Text('宠物档案'),
            border: null,
            trailing: cupertino.CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _save,
              child: Text(
                '保存',
                style: AppText.body.copyWith(
                  color: AppleColors.blueInk(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppGap.page,
              AppGap.md,
              AppGap.page,
              AppGap.huge,
            ),
            sliver: SliverList.list(
              children: [
                _IdentityCard(
                  initial: name.isEmpty ? null : name.substring(0, 1),
                  name: name.isEmpty ? '毛孩子' : name,
                  subtitle: _subtitle(),
                ),
                const SizedBox(height: AppGap.lg),
                AppleGroupedSection(
                  margin: EdgeInsets.zero,
                  dividerInset: 100,
                  footer: _suggestionText(name),
                  children: [
                    _FieldRow(
                      label: '名字',
                      child: TextField(
                        controller: _nameCtrl,
                        textInputAction: TextInputAction.next,
                        style: theme.textTheme.bodyLarge,
                        onChanged: (_) => setState(() {}),
                        decoration: _fieldDecoration('豆豆'),
                      ),
                    ),
                    _FieldRow(
                      label: '品种',
                      child: TextField(
                        controller: _breedCtrl,
                        textInputAction: TextInputAction.next,
                        style: theme.textTheme.bodyLarge,
                        onChanged: (_) => setState(() {}),
                        decoration: _fieldDecoration('英短蓝白'),
                      ),
                    ),
                    _FieldRow(
                      label: '体重',
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _weightCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              style: theme.textTheme.bodyLarge,
                              onChanged: (_) => setState(() {}),
                              decoration: _fieldDecoration('4.2'),
                            ),
                          ),
                          Text(
                            'kg',
                            style: AppText.footnote.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _BirthRow(value: _birth, onTap: _pickBirth),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _subtitle() {
    final breed = _breedCtrl.text.trim();
    final age = Fmt.ageLabel(_birth);
    if (breed.isEmpty) return age;
    return '$breed · $age';
  }

  String _suggestionText(String name) {
    final gram = _suggestGram();
    final portions = (gram / FeedSpec.gramPerPortion).round();
    final who = name.isEmpty ? '宠物' : name;
    return '体重用于换算每日建议投喂量：成猫约为体重的 2%～3%。'
        '$who 每日建议 ${gram.toStringAsFixed(0)} g，约 $portions 份。';
  }

  double _suggestGram() {
    final weight = double.tryParse(_weightCtrl.text.trim()) ?? 4.2;
    return weight * 1000 * 0.025;
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      isDense: true,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      hintText: hint,
    );
  }
}

/// 顶部身份卡：系统蓝浅底 + 连续圆角头像 + 名称/品种。
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.initial,
    required this.name,
    required this.subtitle,
  });

  final String? initial;
  final String name;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(AppGap.lg),
      decoration: ShapeDecoration(
        color: scheme.primary.withValues(alpha: isDark ? 0.18 : 0.08),
        shape: AppRadius.continuous(AppRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: scheme.primary,
              shape: AppRadius.continuous(18),
            ),
            child: initial == null
                ? Icon(
                    cupertino.CupertinoIcons.paw,
                    size: 30,
                    color: scheme.onPrimary,
                  )
                : Text(
                    initial!,
                    style: AppText.title1.copyWith(color: scheme.onPrimary),
                  ),
          ),
          const SizedBox(width: AppGap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title2,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  style: AppText.footnote.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 左标签 + 右控件，对齐 iOS 分组表单。
class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppGap.page),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(label, style: theme.textTheme.bodyLarge),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _BirthRow extends StatelessWidget {
  const _BirthRow({required this.value, required this.onTap});

  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ApplePressable(
      onTap: onTap,
      enforceMinTarget: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppGap.page),
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              SizedBox(
                width: 84,
                child: Text('生日', style: theme.textTheme.bodyLarge),
              ),
              Expanded(
                child: Text(
                  value == null
                      ? '未填写'
                      : '${value!.year}-'
                          '${value!.month.toString().padLeft(2, '0')}-'
                          '${value!.day.toString().padLeft(2, '0')}',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: value == null
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
                ),
              ),
              Icon(
                cupertino.CupertinoIcons.chevron_forward,
                size: 14,
                color: AppleColors.isDark(context)
                    ? AppPalette.tertiaryLabelDark
                    : AppPalette.tertiaryLabelLight,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 生日选择：系统滚轮 + 取消/完成，走底部弹窗。
class _BirthPickerSheet extends StatefulWidget {
  const _BirthPickerSheet({
    required this.initial,
    required this.firstDate,
    required this.lastDate,
  });

  final DateTime initial;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<_BirthPickerSheet> createState() => _BirthPickerSheetState();
}

class _BirthPickerSheetState extends State<_BirthPickerSheet> {
  late DateTime _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
              Text('生日', style: theme.textTheme.headlineSmall),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      services.HapticFeedback.selectionClick();
                      Navigator.of(context).pop(_value);
                    },
                    child: Text(
                      '完成',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppleColors.blueInk(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: scheme.outlineVariant),
        SizedBox(
          height: 216,
          child: cupertino.CupertinoDatePicker(
            mode: cupertino.CupertinoDatePickerMode.date,
            initialDateTime: _value,
            minimumDate: widget.firstDate,
            maximumDate: widget.lastDate,
            dateOrder: cupertino.DatePickerDateOrder.ymd,
            onDateTimeChanged: (value) => setState(() => _value = value),
          ),
        ),
        const SizedBox(height: AppGap.lg),
      ],
    );
  }
}
