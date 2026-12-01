import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/soft_card.dart';

/// 宠物档案：名字、品种、体重、生日。全部存本机。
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _birth ?? now.subtract(const Duration(days: 365)),
      firstDate: DateTime(now.year - 20),
      lastDate: now,
      helpText: '选择生日',
    );
    if (picked != null) setState(() => _birth = picked);
  }

  Future<void> _save() async {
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

    return Scaffold(
      appBar: AppBar(title: const Text('宠物档案')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppGap.page,
            AppGap.md,
            AppGap.page,
            AppGap.huge,
          ),
          children: [
            Center(
              child: Column(
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _nameCtrl.text.isEmpty ? '🐾' : _nameCtrl.text.substring(0, 1),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppGap.sm),
                  Text(
                    Fmt.ageLabel(_birth),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppGap.xl),
            SoftCard(
              padding: const EdgeInsets.all(AppGap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: '名字',
                      hintText: '豆豆',
                    ),
                  ),
                  const SizedBox(height: AppGap.md),
                  TextField(
                    controller: _breedCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: '品种',
                      hintText: '英短蓝白',
                    ),
                  ),
                  const SizedBox(height: AppGap.md),
                  TextField(
                    controller: _weightCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: '体重',
                      suffixText: 'kg',
                      hintText: '4.2',
                    ),
                  ),
                  const SizedBox(height: AppGap.md),
                  InkWell(
                    onTap: _pickBirth,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Text(
                            '生日',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _birth == null
                                ? '未填写'
                                : '${_birth!.year}-${_birth!.month.toString().padLeft(2, '0')}-'
                                    '${_birth!.day.toString().padLeft(2, '0')}',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppGap.xl),
            FilledButton(onPressed: _save, child: const Text('保存')),
            const SizedBox(height: AppGap.md),
            Text(
              '体重用于换算每日建议投喂量：成猫约为体重的 2%～3%，'
              '当前 ${_nameCtrl.text.isEmpty ? '宠物' : _nameCtrl.text} '
              '每日建议 ${_suggestGram().toStringAsFixed(0)} g，'
              '约 ${(_suggestGram() / FeedSpec.gramPerPortion).round()} 份。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _suggestGram() {
    final weight = double.tryParse(_weightCtrl.text.trim()) ?? 4.2;
    return weight * 1000 * 0.025;
  }
}
