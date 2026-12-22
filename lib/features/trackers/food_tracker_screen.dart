import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kMeals = 'omni_meals';
const _kFoods = 'omni_custom_foods';

class FoodTrackerScreen extends StatefulWidget {
  const FoodTrackerScreen({super.key});

  @override
  State<FoodTrackerScreen> createState() => _FoodTrackerScreenState();
}

class _FoodTrackerScreenState extends State<FoodTrackerScreen> {
  List<Map<String, dynamic>> _meals = [];
  List<Map<String, dynamic>> _foods = [];
  bool _loaded = false;
  String _date = todayYmd();
  String _mealType = 'breakfast';

  static const _mealTypes = ['breakfast', 'pre_lunch', 'lunch', 'afternoon_snack', 'dinner', 'bedtime'];
  static const _categories = ['all', 'bread', 'rice', 'protein', 'vegetable', 'fruit', 'dairy', 'snack', 'beverage', 'stew', 'custom'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    if (mounted) setState(() { _meals = readList(_kMeals); _foods = readList(_kFoods); _loaded = true; });
  }

  Future<void> _persistMeals() => writeList(_kMeals, _meals);
  Future<void> _persistFoods() => writeList(_kFoods, _foods);

  String _mealLabel(BuildContext context, String type) {
    const map = {
      'breakfast': 'food.breakfast',
      'pre_lunch': 'food.meal_pre_lunch',
      'lunch': 'food.lunch',
      'afternoon_snack': 'food.meal_afternoon_snack',
      'dinner': 'food.dinner',
      'bedtime': 'food.meal_bedtime',
    };
    return context.t(map[type] ?? 'food.snack');
  }

  String _catLabel(BuildContext context, String cat) {
    const map = {
      'all': 'food.all',
      'bread': 'food.bread_grains',
      'rice': 'food.rice',
      'protein': 'food.protein',
      'vegetable': 'food.vegetables',
      'fruit': 'food.fruits',
      'dairy': 'food.dairy',
      'snack': 'food.snacks',
      'beverage': 'food.beverages',
      'stew': 'food.stews',
      'custom': 'food.my_foods',
    };
    return context.t(map[cat] ?? 'food.all');
  }

  String _giLabel(BuildContext context, String gi) {
    if (gi == 'low') return context.t('food.low_gi');
    if (gi == 'medium') return context.t('food.medium_gi');
    return context.t('food.high_gi');
  }

  Color _giColor(BuildContext context, String gi) {
    final c = context.colors;
    if (gi == 'low') return c.statusGood;
    if (gi == 'medium') return c.statusWarn;
    return c.statusBad;
  }

  Map<String, dynamic>? _foodById(String id) {
    for (final f in _foods) {
      if (f['id'] == id) return f;
    }
    return null;
  }

  double _calcCarbs(List<Map<String, dynamic>> selected) {
    var total = 0.0;
    for (final sf in selected) {
      final f = _foodById((sf['itemId'] ?? '').toString());
      if (f == null) continue;
      final serving = ((f['servingSize'] as num?)?.toDouble() ?? 1) <= 0 ? 1.0 : (f['servingSize'] as num).toDouble();
      final carbs = (f['carbsPerServing'] as num?)?.toDouble() ?? 0;
      total += carbs * (((sf['quantity'] as num?)?.toDouble() ?? 0) / serving);
    }
    return (total * 10).round() / 10;
  }

  List<Map<String, dynamic>> _mealsForDay(String date) => _meals.where((m) => m['date'] == date).toList();

  Map<String, dynamic>? _currentMeal(String date, String type) {
    for (final m in _meals) {
      if (m['date'] == date && m['mealType'] == type) return m;
    }
    return null;
  }

  Future<void> _openMealBuilder() async {
    final existing = _currentMeal(_date, _mealType);
    final selected = <Map<String, dynamic>>[
      for (final f in ((existing?['foods'] as List?) ?? const [])) Map<String, dynamic>.from(f as Map),
    ];
    final beforeCtrl = TextEditingController(text: existing?['bloodSugarBefore']?.toString() ?? '');
    final afterCtrl = TextEditingController(text: existing?['bloodSugarAfter']?.toString() ?? '');
    final insulinCtrl = TextEditingController(text: existing?['insulinDose']?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?['notes']?.toString() ?? '');
    var search = '';
    var cat = 'all';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.colors;
        return StatefulBuilder(builder: (ctx, setSheet) {
          final filtered = _foods.where((f) {
            final matchesCat = cat == 'all' || (cat == 'custom' ? f['isCustom'] == true : f['category'] == cat);
            final s = search.toLowerCase();
            final matchesSearch = s.isEmpty || (f['name'] ?? '').toString().toLowerCase().contains(s) || (f['nameFa'] ?? '').toString().toLowerCase().contains(s);
            return matchesCat && matchesSearch;
          }).toList();
          final totalCarbs = _calcCarbs(selected);
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.86,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('${ctx.t('food.log_meal')} · ${_mealLabel(ctx, _mealType)}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary))),
                      IconButton(onPressed: () => Navigator.of(ctx).pop(false), icon: const Icon(Icons.close)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: InputDecoration(prefixIcon: const Icon(Icons.search, size: 18), labelText: ctx.t('food.search_foods')),
                    onChanged: (v) => setSheet(() => search = v.trim()),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final ct in _categories)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(label: Text(_catLabel(ctx, ct)), selected: cat == ct, onSelected: (_) => setSheet(() => cat = ct)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_foods.isEmpty)
                    Expanded(child: Center(child: Text(ctx.t('food.no_foods'), style: TextStyle(color: c.textMuted))))
                  else if (filtered.isEmpty)
                    Expanded(child: Center(child: Text(ctx.t('food.no_foods'), style: TextStyle(color: c.textMuted))))
                  else
                    Expanded(
                      child: ListView(
                        children: [
                          for (final f in filtered)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('${f['name']}${(f['nameFa'] ?? '').toString().isNotEmpty ? ' · ${f['nameFa']}' : ''}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                              subtitle: Text('${f['carbsPerServing'] ?? 0}g ${ctx.t('food.carbs')} · ${ctx.t('food.serving')}: ${f['servingSize'] ?? 1} ${f['servingUnit'] ?? ''} · ${_giLabel(ctx, (f['giLevel'] ?? 'medium').toString())}', style: TextStyle(fontSize: 11.5, color: _giColor(ctx, (f['giLevel'] ?? 'medium').toString()))),
                              trailing: IconButton(
                                icon: Icon(Icons.add_circle_outline, color: c.brand),
                                onPressed: () {
                                  setSheet(() {
                                    final i = selected.indexWhere((s) => s['itemId'] == f['id']);
                                    if (i >= 0) {
                                      selected[i] = {...selected[i], 'quantity': ((selected[i]['quantity'] as num?) ?? 1) + 1};
                                    } else {
                                      selected.add({'itemId': f['id'], 'quantity': 1, 'unit': f['servingUnit'] ?? ''});
                                    }
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (selected.isNotEmpty) ...[
                    const Divider(),
                    Text(ctx.t('food.selected_foods'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    SizedBox(
                      height: 48,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (var i = 0; i < selected.length; i++)
                            Builder(builder: (_) {
                              final sf = selected[i];
                              final f = _foodById((sf['itemId'] ?? '').toString());
                              return Padding(
                                padding: const EdgeInsets.only(right: 8, top: 6),
                                child: InputChip(
                                  label: Text('${f?['name'] ?? ctx.t('food.unknown_name')} × ${sf['quantity']} ${sf['unit'] ?? ''}'),
                                  onPressed: () => setSheet(() => selected[i] = {...sf, 'quantity': ((sf['quantity'] as num?) ?? 1) + 1}),
                                  onDeleted: () {
                                    setSheet(() {
                                      if (((sf['quantity'] as num?) ?? 1) <= 1) {
                                        selected.removeAt(i);
                                      } else {
                                        selected[i] = {...sf, 'quantity': ((sf['quantity'] as num?) ?? 1) - 1};
                                      }
                                    });
                                  },
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    Text('${ctx.t('food.total_carbs')}: ${totalCarbs}g', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.brand)),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(child: TextField(controller: beforeCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ctx.t('food.blood_sugar_before'), hintText: ctx.t('food.blood_sugar_placeholder')))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: afterCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ctx.t('food.blood_sugar_after'), hintText: ctx.t('food.blood_sugar_placeholder')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: insulinCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: ctx.t('food.insulin_dose'), hintText: ctx.t('food.units')))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: notesCtrl, decoration: InputDecoration(labelText: ctx.t('food.notes_field')))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (selected.isEmpty) {
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(ctx.t('food.no_foods'))));
                          return;
                        }
                        final entry = <String, dynamic>{
                          'id': existing?['id'] ?? newId(),
                          'date': _date,
                          'mealType': _mealType,
                          'foods': selected,
                          'totalCarbs': _calcCarbs(selected),
                          if (int.tryParse(beforeCtrl.text.trim()) != null) 'bloodSugarBefore': int.parse(beforeCtrl.text.trim()),
                          if (int.tryParse(afterCtrl.text.trim()) != null) 'bloodSugarAfter': int.parse(afterCtrl.text.trim()),
                          if (int.tryParse(insulinCtrl.text.trim()) != null) 'insulinDose': int.parse(insulinCtrl.text.trim()),
                          if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                        };
                        setState(() {
                          _meals.removeWhere((m) => m['id'] == entry['id'] || (m['date'] == _date && m['mealType'] == _mealType));
                          _meals.insert(0, entry);
                        });
                        await _persistMeals();
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      },
                      child: Text(ctx.t('food.save_meal')),
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
    beforeCtrl.dispose();
    afterCtrl.dispose();
    insulinCtrl.dispose();
    notesCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('food.meal_saved'))));
    }
  }

  Future<void> _openFoodManager() async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CustomFoodsSheet(
        foods: _foods,
        onDelete: (id) async {
          setState(() => _foods.removeWhere((f) => f['id'] == id));
          await _persistFoods();
        },
        onAdd: (food) async {
          setState(() => _foods.add(food));
          await _persistFoods();
        },
      ),
    );
    if (res == true && mounted) setState(() {});
  }

  Future<void> _deleteMeal(Map<String, dynamic> m) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _meals.removeWhere((x) => x['id'] == m['id']));
    await _persistMeals();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final dayMeals = _mealsForDay(_date);
    final totalCarbs = dayMeals.fold<double>(0, (a, m) => a + ((m['totalCarbs'] as num?)?.toDouble() ?? 0));
    final afterVals = dayMeals.map((m) => m['bloodSugarAfter']).whereType<num>().toList();
    final avgSugar = afterVals.isEmpty ? null : (afterVals.reduce((a, b) => a + b) / afterVals.length).round();
    final current = _currentMeal(_date, _mealType);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'food.title', icon: Icons.restaurant_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 6),
            Expanded(child: ElevatedButton.icon(onPressed: _openMealBuilder, icon: const Icon(Icons.add, size: 17), label: Text(context.t('food.log_meal'), overflow: TextOverflow.ellipsis))),
            const SizedBox(width: 6),
            Expanded(child: OutlinedButton.icon(onPressed: _openFoodManager, icon: const Icon(Icons.add_box_outlined, size: 16), label: Text(context.t('food.add_food'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('food.total_carbs_today'), value: '${totalCarbs.toStringAsFixed(totalCarbs == totalCarbs.roundToDouble() ? 0 : 1)}g'),
          parityStat(context, label: context.t('food.meals_logged'), value: '${dayMeals.length}/6'),
          parityStat(context, label: context.t('food.avg_blood_sugar'), value: avgSugar == null ? '—' : '$avgSugar ${context.t('common.mg_dl')}'),
          parityStat(context, label: context.t('food.target_carbs'), value: '~150g'),
        ]),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final t in _mealTypes)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(label: Text(_mealLabel(context, t)), selected: _mealType == t, onSelected: (_) => setState(() => _mealType = t)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OmniCard(
          child: current == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${context.t('food.no_meal_logged')} ${_mealLabel(context, _mealType)}', style: TextStyle(fontSize: 13, color: c.textMuted)),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _openMealBuilder, child: Text(context.t('food.log_meal'))),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('${_mealLabel(context, _mealType)} · ${current['totalCarbs'] ?? 0}g ${context.t('food.carbs')}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary))),
                        IconButton(icon: Icon(Icons.edit_outlined, size: 17, color: c.textMuted), onPressed: _openMealBuilder),
                        IconButton(icon: Icon(Icons.close, size: 17, color: c.textMuted), onPressed: () => _deleteMeal(current)),
                      ],
                    ),
                    for (final sf in ((current['foods'] as List?) ?? const []))
                      Builder(builder: (ctx) {
                        final m = Map<String, dynamic>.from(sf as Map);
                        final f = _foodById((m['itemId'] ?? '').toString());
                        final serving = ((f?['servingSize'] as num?)?.toDouble() ?? 1) <= 0 ? 1.0 : (f!['servingSize'] as num).toDouble();
                        final carbs = ((f?['carbsPerServing'] as num?)?.toDouble() ?? 0) * (((m['quantity'] as num?)?.toDouble() ?? 0) / serving);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(child: Text('${f?['name'] ?? ctx.t('food.unknown_name')} × ${m['quantity']} ${m['unit'] ?? ''}', style: TextStyle(fontSize: 12.5, color: c.textSecondary))),
                              Text('${carbs.toStringAsFixed(1)}g', style: TextStyle(fontSize: 12, color: c.textTertiary)),
                            ],
                          ),
                        );
                      }),
                    if (current['bloodSugarBefore'] != null || current['bloodSugarAfter'] != null || current['insulinDose'] != null || (current['notes'] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('${current['bloodSugarBefore'] != null ? '${context.t('food.blood_sugar_before')}: ${current['bloodSugarBefore']} · ' : ''}${current['bloodSugarAfter'] != null ? '${context.t('food.blood_sugar_after')}: ${current['bloodSugarAfter']} · ' : ''}${current['insulinDose'] != null ? '${context.t('food.insulin_dose')}: ${current['insulinDose']} ${context.t('food.units')}' : ''}${(current['notes'] ?? '').toString().isNotEmpty ? '\n${current['notes']}' : ''}', style: TextStyle(fontSize: 12, color: c.textSecondary)),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        Text('${context.t('food.history')} (${_meals.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_meals.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('food.no_meal_logged'), style: TextStyle(color: c.textMuted))))
        else
          for (final m in _meals)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (m['date'] ?? '').toString())} · ${_mealLabel(context, (m['mealType'] ?? 'breakfast').toString())} · ${m['totalCarbs'] ?? 0}g',
              subtitle: '${context.t('food.carbs_summary', {'carbs': '${m['totalCarbs'] ?? 0}', 'date': fmtDateShort(context, (m['date'] ?? '').toString())})}${m['bloodSugarBefore'] != null ? ' · ${context.t('food.blood_sugar_before')}: ${m['bloodSugarBefore']}' : ''}${m['bloodSugarAfter'] != null ? ' · ${context.t('food.blood_sugar_after')}: ${m['bloodSugarAfter']}' : ''}${(m['notes'] ?? '').toString().isNotEmpty ? '\n${m['notes']}' : ''}',
              onDelete: () => _deleteMeal(m),
            ),
        OmniCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('food.carb_counting_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
              const SizedBox(height: 6),
              Text(context.t('food.carb_counting_text'), style: TextStyle(fontSize: 12.5, color: c.textSecondary, height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomFoodsSheet extends StatefulWidget {
  final List<Map<String, dynamic>> foods;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(Map<String, dynamic> food) onAdd;

  const _CustomFoodsSheet({required this.foods, required this.onDelete, required this.onAdd});

  @override
  State<_CustomFoodsSheet> createState() => _CustomFoodsSheetState();
}

class _CustomFoodsSheetState extends State<_CustomFoodsSheet> {
  bool _showForm = false;
  final _name = TextEditingController();
  final _nameAlt = TextEditingController();
  final _carbs = TextEditingController();
  final _protein = TextEditingController();
  final _fat = TextEditingController();
  final _calories = TextEditingController();
  final _unit = TextEditingController();
  final _size = TextEditingController(text: '1');
  String _category = 'other';
  String _gi = 'medium';

  @override
  void dispose() {
    for (final c in [_name, _nameAlt, _carbs, _protein, _fat, _calories, _unit, _size]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _carbs.text.trim().isEmpty) return;
    final food = <String, dynamic>{
      'id': newId(),
      'name': _name.text.trim(),
      if (_nameAlt.text.trim().isNotEmpty) 'nameFa': _nameAlt.text.trim(),
      'category': _category,
      'carbsPerServing': double.tryParse(_carbs.text.trim()) ?? 0,
      'proteinPerServing': double.tryParse(_protein.text.trim()) ?? 0,
      'fatPerServing': double.tryParse(_fat.text.trim()) ?? 0,
      'caloriesPerServing': double.tryParse(_calories.text.trim()) ?? 0,
      'giLevel': _gi,
      'servingUnit': _unit.text.trim().isEmpty ? 'serving' : _unit.text.trim(),
      'servingSize': double.tryParse(_size.text.trim()) ?? 1,
      'isIranian': false,
      'isCustom': true,
    };
    await widget.onAdd(food);
    if (mounted) {
      setState(() {
        _showForm = false;
        _name.clear(); _nameAlt.clear(); _carbs.clear(); _protein.clear(); _fat.clear(); _calories.clear(); _unit.clear(); _size.text = '1';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(context.t('food.my_foods'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary))),
              TextButton.icon(onPressed: () => setState(() => _showForm = !_showForm), icon: Icon(_showForm ? Icons.list : Icons.add, size: 16), label: Text(context.t(_showForm ? 'food.my_foods' : 'food.add_food'))),
              IconButton(onPressed: () => Navigator.of(context).pop(true), icon: const Icon(Icons.close)),
            ],
          ),
          if (_showForm)
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(controller: _name, decoration: InputDecoration(labelText: context.t('food.food_name_en'))),
                    const SizedBox(height: 8),
                    TextField(controller: _nameAlt, decoration: InputDecoration(labelText: context.t('food.food_name_alt'))),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final ct in ['bread', 'rice', 'protein', 'vegetable', 'fruit', 'dairy', 'snack', 'beverage', 'stew', 'other'])
                          ChoiceChip(label: Text(ct == 'other' ? context.t('food.custom') : context.t(_categoriesMap[ct] ?? 'food.all')), selected: _category == ct, onSelected: (_) => setState(() => _category = ct)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: TextField(controller: _carbs, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.carbs_g')))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _protein, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.protein_g')))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: TextField(controller: _fat, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.fat')))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _calories, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.calories')))),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final g in ['low', 'medium', 'high'])
                          ChoiceChip(label: Text(context.t('food.${g}_gi')), selected: _gi == g, onSelected: (_) => setState(() => _gi = g)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: TextField(controller: _unit, decoration: InputDecoration(labelText: context.t('food.serving_unit')))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _size, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.serving_size')))),
                    ]),
                    const SizedBox(height: 12),
                    SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _save, child: Text(context.t('common.save')))),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: widget.foods.isEmpty
                  ? Center(child: Text(context.t('food.no_foods'), style: TextStyle(color: c.textMuted)))
                  : ListView(
                      children: [
                        for (final f in widget.foods)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text((f['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                            subtitle: Text('${f['carbsPerServing'] ?? 0}g ${context.t('food.carbs')} · ${f['proteinPerServing'] ?? 0}g ${context.t('food.protein')} · ${f['fatPerServing'] ?? 0}g ${context.t('food.fat')} · ${f['caloriesPerServing'] ?? 0} kcal', style: const TextStyle(fontSize: 11.5)),
                            trailing: IconButton(icon: Icon(Icons.close, size: 17, color: c.textMuted), onPressed: () async {
                              await widget.onDelete((f['id'] ?? '').toString());
                              if (mounted) setState(() {});
                            }),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  static const _categoriesMap = {
    'bread': 'food.bread_grains',
    'rice': 'food.rice',
    'protein': 'food.protein',
    'vegetable': 'food.vegetables',
    'fruit': 'food.fruits',
    'dairy': 'food.dairy',
    'snack': 'food.snacks',
    'beverage': 'food.beverages',
    'stew': 'food.stews',
  };
}
