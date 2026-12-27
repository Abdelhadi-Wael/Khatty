import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/models/assessment_state.dart';
import '../../core/models/profile.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';

class BasicInfoResult {
  const BasicInfoResult({
    required this.name,
    required this.hand,
    required this.basicInfo,
  });

  final String name;
  final Hand hand;
  final ChildBasicInfo basicInfo;
}

/// Step 1 — Basic Information (`المعلومات الأساسية`) matching Khatty's design.
class BasicInfoPage extends StatefulWidget {
  const BasicInfoPage({super.key, this.profile});

  final Profile? profile;

  @override
  State<BasicInfoPage> createState() => _BasicInfoPageState();
}

class _BasicInfoPageState extends State<BasicInfoPage> {
  static const _academicKeys = [
    'excellent',
    'good',
    'average',
    'below_average',
  ];

  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.profile?.name ?? '',
  );
  late final _ageController = TextEditingController(
    text: (widget.profile?.basicInfo.age ?? 7).toString(),
  );
  late final _countryController = TextEditingController(
    text: widget.profile?.basicInfo.country ?? '',
  );
  bool _countryInitialized = false;
  late DateTime _birthDate =
      DateTime.tryParse(widget.profile?.basicInfo.birthDate ?? '') ??
      DateTime(2019, 5, 14);
  late Hand _hand = widget.profile?.hand ?? Hand.right;
  late int _academicIndex = _resolveAcademicIndex(
    widget.profile?.basicInfo.academicPerformance,
  );
  late int _unitIndex = widget.profile?.basicInfo.ageUnit == 'months' ? 1 : 0;

  static int _resolveAcademicIndex(String? code) {
    final idx = _academicKeys.indexOf(code ?? 'good');
    return idx >= 0 ? idx : 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_countryInitialized) {
      _countryInitialized = true;
      if (_countryController.text.trim().isEmpty) {
        _countryController.text = context.l10n.t('Egypt', 'مصر');
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  String get _formattedDate {
    final y = _birthDate.year.toString().padLeft(4, '0');
    final m = _birthDate.month.toString().padLeft(2, '0');
    final d = _birthDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(2005),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _birthDate = picked);
    }
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsedAge = int.tryParse(_ageController.text.trim());
    Navigator.of(context).pop(
      BasicInfoResult(
        name: _nameController.text.trim(),
        hand: _hand,
        basicInfo: ChildBasicInfo(
          completed: true,
          age: parsedAge,
          ageUnit: _unitIndex == 1 ? 'months' : 'years',
          birthDate: _formattedDate,
          country: _countryController.text.trim(),
          academicPerformance: _academicKeys[_academicIndex],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final academicLabels = [
      l.t('Excellent', 'ممتاز'),
      l.t('Good', 'جيد'),
      l.t('Average', 'متوسط'),
      l.t('Below average', 'أقل من المتوسط'),
    ];
    final unitLabels = [l.t('Years', 'سنة'), l.t('Months', 'شهر')];

    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('Basic information', 'المعلومات الأساسية')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                KhattyPastelCard(
                  background: KhattyColors.surfaceCard,
                  borderColor: KhattyColors.surfaceBorder,
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          key: const Key('basic-name'),
                          controller: _nameController,
                          decoration: InputDecoration(
                            labelText: l.t('Child name', 'اسم الطفل'),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return l.t(
                                'Please enter the child name',
                                'من فضلك أدخل اسم الطفل',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const Key('basic-age'),
                                controller: _ageController,
                                keyboardType: TextInputType.number,
                                textDirection: TextDirection.ltr,
                                decoration: InputDecoration(
                                  labelText: l.t('Age', 'العمر'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                initialValue: _unitIndex,
                                decoration: InputDecoration(
                                  labelText: l.t('Unit', 'الوحدة'),
                                ),
                                items: [
                                  for (var i = 0; i < unitLabels.length; i++)
                                    DropdownMenuItem(
                                      value: i,
                                      child: Text(unitLabels[i]),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _unitIndex = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _pickDate,
                                borderRadius: BorderRadius.circular(
                                  KhattyRadii.clinical,
                                ),
                                child: InputDecorator(
                                  decoration: InputDecoration(
                                    labelText: l.t(
                                      'Birth date',
                                      'تاريخ الميلاد',
                                    ),
                                    suffixIcon: const Icon(
                                      Icons.calendar_today_rounded,
                                      size: 18,
                                      color: KhattyColors.primary,
                                    ),
                                  ),
                                  child: Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      _formattedDate,
                                      style: text.bodyMedium?.copyWith(
                                        color: KhattyColors.childInk,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _countryController,
                                decoration: InputDecoration(
                                  labelText: l.t('Country', 'الدولة'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Text(
                          l.writingHand,
                          style: text.titleSmall?.copyWith(
                            color: KhattyColors.childInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _OptionBox(
                                label: l.t('Left', 'أيسر'),
                                selected: _hand == Hand.left,
                                onTap: () => setState(() => _hand = Hand.left),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _OptionBox(
                                label: l.t('Right', 'أيمن'),
                                selected: _hand == Hand.right,
                                onTap: () => setState(() => _hand = Hand.right),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Text(
                          l.t('Academic performance', 'الأداء الدراسي'),
                          style: text.titleSmall?.copyWith(
                            color: KhattyColors.childInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _OptionBox(
                                label: academicLabels[0],
                                selected: _academicIndex == 0,
                                onTap: () => setState(() => _academicIndex = 0),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _OptionBox(
                                label: academicLabels[1],
                                selected: _academicIndex == 1,
                                onTap: () => setState(() => _academicIndex = 1),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _OptionBox(
                                label: academicLabels[2],
                                selected: _academicIndex == 2,
                                onTap: () => setState(() => _academicIndex = 2),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _OptionBox(
                                label: academicLabels[3],
                                selected: _academicIndex == 3,
                                onTap: () => setState(() => _academicIndex = 3),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          key: const Key('basic-submit'),
                          onPressed: _submit,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(54),
                          ),
                          child: Text(l.t('Save & continue', 'حفظ ومتابعة')),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionBox extends StatelessWidget {
  const _OptionBox({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? KhattyColors.primarySoft : KhattyColors.surfaceCard,
      borderRadius: BorderRadius.circular(KhattyRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KhattyRadii.card),
        child: AnimatedContainer(
          duration: KhattyMotion.fast,
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KhattyRadii.card),
            border: Border.all(
              color: selected
                  ? KhattyColors.primary
                  : KhattyColors.surfaceBorder,
              width: selected ? 1.8 : 1.2,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: KhattyTheme.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected
                  ? KhattyColors.primaryDark
                  : KhattyColors.childInk,
            ),
          ),
        ),
      ),
    );
  }
}
