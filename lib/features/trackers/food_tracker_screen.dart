import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_food';

enum GiLevel { low, medium, high }

class FoodItem {
  final String id;
  final String name;
  final String? nameFa;
  final String category;
  final double carbs;
  final double protein;
  final double fat;
  final int calories;
  final GiLevel giLevel;
  final String servingUnit;
  final double servingSize;
  final bool isCustom;

  const FoodItem({
    required this.id,
    required this.name,
    this.nameFa,
    required this.category,
    required this.carbs,
    required this.protein,
    required this.fat,
    required this.calories,
    required this.giLevel,
    required this.servingUnit,
    required this.servingSize,
    this.isCustom = false,
  });
}

class MealLog {
  final String id;
  final String date;
  final String mealType;
  final List<Map<String, dynamic>> foods;
  final double totalCarbs;
  final double? bloodSugarBefore;
  final double? bloodSugarAfter;
  final double? insulinDose;
  final String? notes;

  MealLog({
    required this.id,
    required this.date,
    required this.mealType,
    required this.foods,
    required this.totalCarbs,
    this.bloodSugarBefore,
    this.bloodSugarAfter,
    this.insulinDose,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'mealType': mealType,
        'foods': foods,
        'totalCarbs': totalCarbs,
        'bloodSugarBefore': bloodSugarBefore,
        'bloodSugarAfter': bloodSugarAfter,
        'insulinDose': insulinDose,
        'notes': notes,
      };

  factory MealLog.fromJson(Map<String, dynamic> j) => MealLog(
        id: j['id'] as String,
        date: j['date'] as String,
        mealType: j['mealType'] as String,
        foods: (j['foods'] as List? ?? []).map((x) => Map<String, dynamic>.from(x as Map)).toList(),
        totalCarbs: (j['totalCarbs'] as num? ?? 0).toDouble(),
        bloodSugarBefore: (j['bloodSugarBefore'] as num?)?.toDouble(),
        bloodSugarAfter: (j['bloodSugarAfter'] as num?)?.toDouble(),
        insulinDose: (j['insulinDose'] as num?)?.toDouble(),
        notes: j['notes'] as String?,
      );
}

class FoodTrackerScreen extends StatefulWidget {
  const FoodTrackerScreen({super.key});

  @override
  State<FoodTrackerScreen> createState() => _FoodTrackerScreenState();
}

class _FoodTrackerScreenState extends State<FoodTrackerScreen> {
  List<MealLog> _logs = [];
  bool _loaded = false;
  String _selectedMealType = 'breakfast';

  final List<Map<String, String>> _mealTypes = const [
    {'id': 'breakfast', 'name': 'Breakfast', 'nameFa': 'صبحانه'},
    {'id': 'pre_lunch', 'name': 'Pre-Lunch Snack', 'nameFa': 'میان‌وعده قبل ناهار'},
    {'id': 'lunch', 'name': 'Lunch', 'nameFa': 'ناهار'},
    {'id': 'afternoon_snack', 'name': 'Afternoon Snack', 'nameFa': 'عصرانه'},
    {'id': 'dinner', 'name': 'Dinner', 'nameFa': 'شام'},
    {'id': 'bedtime', 'name': 'Bedtime Snack', 'nameFa': 'قبل از خواب'},
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    setState(() {
      _logs = raw.map(MealLog.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _logs.map((l) => l.toJson()).toList());

  Future<void> _deleteMeal(String id) async {
    setState(() => _logs.removeWhere((l) => l.id == id));
    await _persist();
  }

  void _openAddMealSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddMealSheet(
        mealType: _selectedMealType,
        onSave: (newLog) async {
          setState(() {
            _logs.removeWhere((l) => l.date == newLog.date && l.mealType == newLog.mealType);
            _logs.insert(0, newLog);
          });
          await _persist();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    final todayYmd = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todayMeals = _logs.where((l) => l.date == todayYmd).toList();
    final todayCarbs = todayMeals.fold<double>(0, (sum, l) => sum + l.totalCarbs);
    final currentMeal = todayMeals.firstWhere((l) => l.mealType == _selectedMealType, orElse: () => MealLog(id: '', date: '', mealType: '', foods: [], totalCarbs: 0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.restaurant_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('food.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),

        // Summary cards
        Row(
          children: [
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('food.total_carbs_today'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('${todayCarbs.round()}g', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('food.meals_logged'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('${todayMeals.length}/6', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.brand)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Meal type tabs
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final m in _mealTypes)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(Localizations.localeOf(context).languageCode == 'fa' || Localizations.localeOf(context).languageCode == 'ar' ? m['nameFa']! : m['name']!),
                    selected: _selectedMealType == m['id'],
                    onSelected: (_) => setState(() => _selectedMealType = m['id']!),
                    selectedColor: c.brand,
                    labelStyle: TextStyle(color: _selectedMealType == m['id'] ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12),
                    backgroundColor: c.bgTertiary,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Current meal detail card
        OmniCard(
          padding: const EdgeInsets.all(18),
          child: currentMeal.id.isNotEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.t('food.logged_meal'),
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline, size: 18, color: c.statusBad),
                          onPressed: () => _deleteMeal(currentMeal.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final item in currentMeal.foods)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(item['name']?.toString() ?? context.t('food.unknown_name'), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                            Text('${item['quantity']} ${item['unit']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary)),
                          ],
                        ),
                      ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(context.t('food.total_carbs'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        Text('${currentMeal.totalCarbs.round()}g', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.brand)),
                      ],
                    ),
                    if (currentMeal.bloodSugarBefore != null || currentMeal.insulinDose != null) ...[
                      const SizedBox(height: 8),
                      if (currentMeal.bloodSugarBefore != null)
                        Text('${context.t('food.blood_sugar_before')}: ${currentMeal.bloodSugarBefore!.round()} mg/dL', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                      if (currentMeal.insulinDose != null)
                        Text('${context.t('food.insulin_dose')}: ${currentMeal.insulinDose!.round()} ${context.t('food.units')}', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    ],
                  ],
                )
              : Column(
                  children: [
                    Icon(Icons.restaurant_outlined, size: 30, color: c.textMuted),
                    const SizedBox(height: 8),
                    Text(context.t('food.no_meal_logged'), style: TextStyle(fontSize: 13, color: c.textMuted)),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _openAddMealSheet,
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(context.t('food.log_meal')),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 22),

        // Logged meals history list
        Text(context.t('food.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_logs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('food.no_meal_logged'), style: TextStyle(color: c.textMuted))),
          )
        else
          for (final log in _logs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OmniCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(log.mealType.toUpperCase(), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.brand)),
                          const SizedBox(height: 2),
                          Text(
                            log.foods.map((f) => f['name']).join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                          ),
                          Text(context.t('food.carbs_summary', {'carbs': '${log.totalCarbs.round()}', 'date': log.date}), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        ],
                      ),
                    ),
                    IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _deleteMeal(log.id)),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _AddMealSheet extends StatefulWidget {
  final String mealType;
  final Future<void> Function(MealLog log) onSave;

  const _AddMealSheet({required this.mealType, required this.onSave});

  @override
  State<_AddMealSheet> createState() => _AddMealSheetState();
}

class _AddMealSheetState extends State<_AddMealSheet> {
  final _foodNameController = TextEditingController();
  final _carbsController = TextEditingController();
  final _bsBeforeController = TextEditingController();
  final _bsAfterController = TextEditingController();
  final _insulinController = TextEditingController();
  final _notesController = TextEditingController();
  final List<Map<String, dynamic>> _selectedFoods = [];

  @override
  void dispose() {
    _foodNameController.dispose();
    _carbsController.dispose();
    _bsBeforeController.dispose();
    _bsAfterController.dispose();
    _insulinController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _addFoodItem() {
    final name = _foodNameController.text.trim();
    final carbs = double.tryParse(_carbsController.text.trim()) ?? 0;
    if (name.isEmpty) return;

    setState(() {
      _selectedFoods.add({
        'name': name,
        'carbs': carbs,
        'quantity': 1,
        'unit': 'serving',
      });
      _foodNameController.clear();
      _carbsController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totalCarbs = _selectedFoods.fold<double>(0, (sum, f) => sum + (f['carbs'] as num).toDouble() * (f['quantity'] as num).toDouble());

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              Text('${context.t('food.log_meal')} (${widget.mealType})', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(controller: _foodNameController, decoration: InputDecoration(labelText: context.t('food.name'))),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(controller: _carbsController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.carbs_g'))),
                  ),
                  IconButton(icon: Icon(Icons.add_circle, color: c.brand), onPressed: _addFoodItem),
                ],
              ),
              const SizedBox(height: 12),

              if (_selectedFoods.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.bgSecondary, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.t('food.selected_foods'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textMuted)),
                      const SizedBox(height: 6),
                      for (var i = 0; i < _selectedFoods.length; i++)
                        Row(
                          children: [
                            Expanded(child: Text(_selectedFoods[i]['name'], style: TextStyle(fontSize: 12.5, color: c.textPrimary))),
                            Text('${_selectedFoods[i]['carbs']}g', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.brand)),
                            IconButton(
                              icon: Icon(Icons.remove_circle_outline, size: 16, color: c.statusBad),
                              onPressed: () => setState(() => _selectedFoods.removeAt(i)),
                            ),
                          ],
                        ),
                      const Divider(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(context.t('food.total_carbs'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                          Text('${totalCarbs.round()}g', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.brand)),
                        ],
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(controller: _bsBeforeController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.blood_sugar_before'))),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(controller: _bsAfterController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.blood_sugar_after'))),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: _insulinController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.insulin_dose'))),
              const SizedBox(height: 10),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('common.notes'))),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_selectedFoods.isEmpty && _foodNameController.text.trim().isEmpty) return;
                    if (_selectedFoods.isEmpty) _addFoodItem();

                    final log = MealLog(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                      mealType: widget.mealType,
                      foods: _selectedFoods,
                      totalCarbs: totalCarbs > 0 ? totalCarbs : (double.tryParse(_carbsController.text.trim()) ?? 0),
                      bloodSugarBefore: double.tryParse(_bsBeforeController.text.trim()),
                      bloodSugarAfter: double.tryParse(_bsAfterController.text.trim()),
                      insulinDose: double.tryParse(_insulinController.text.trim()),
                      notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
                    );

                    await widget.onSave(log);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(context.t('common.save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
