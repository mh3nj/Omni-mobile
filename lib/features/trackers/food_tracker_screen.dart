import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_food';

class _Meal {
  final String id;
  final String name;
  final String? altName;
  final int? calories;
  final double? carbs;
  final double? protein;
  final double? fat;
  final String? notes;
  final DateTime time;

  _Meal({required this.id, required this.name, this.altName, this.calories, this.carbs, this.protein, this.fat, this.notes, required this.time});

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'altName': altName,
        'calories': calories,
        'carbs': carbs,
        'protein': protein,
        'fat': fat,
        'notes': notes,
        'time': time.toIso8601String(),
      };

  factory _Meal.fromJson(Map<String, dynamic> j) => _Meal(
        id: j['id'] as String,
        name: j['name'] as String,
        altName: j['altName'] as String?,
        calories: j['calories'] == null ? null : (j['calories'] as num).toInt(),
        carbs: j['carbs'] == null ? null : (j['carbs'] as num).toDouble(),
        protein: j['protein'] == null ? null : (j['protein'] as num).toDouble(),
        fat: j['fat'] == null ? null : (j['fat'] as num).toDouble(),
        notes: j['notes'] as String?,
        time: DateTime.parse(j['time'] as String),
      );
}

class FoodTrackerScreen extends StatefulWidget {
  const FoodTrackerScreen({super.key});

  @override
  State<FoodTrackerScreen> createState() => _FoodTrackerScreenState();
}

class _FoodTrackerScreenState extends State<FoodTrackerScreen> {
  List<_Meal> _meals = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    setState(() {
      _meals = raw.map(_Meal.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _meals.map((m) => m.toJson()).toList());

  Future<void> _add(String name, int? cal, double? carbs, double? protein, double? fat, {String? altName, String? notes}) async {
    setState(() {
      _meals.insert(0, _Meal(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, altName: altName, calories: cal, carbs: carbs, protein: protein, fat: fat, notes: notes, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _meals.removeWhere((m) => m.id == id));
    await _persist();
  }

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddMealSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final todayMeals = _meals.where((m) => _isToday(m.time)).toList();
    final todayCalories = todayMeals.fold(0, (sum, m) => sum + (m.calories ?? 0));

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
        Row(
          children: [
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('food.meals_logged'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('${todayMeals.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                    Text(context.t('food.calories'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('$todayCalories', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('food.log_meal'))),
        ),
        const SizedBox(height: 22),
        if (_meals.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('food.no_meal_logged'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final m in _meals)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                              Text(
                                [
                                  if (m.calories != null) '${m.calories} kcal',
                                  if (m.carbs != null) '${m.carbs!.toStringAsFixed(0)}g ${context.t('food.carbs')}',
                                ].join(' · '),
                                style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                              ),
                              Text(DateFormat('MMM d, HH:mm').format(m.time), style: TextStyle(fontSize: 11, color: c.textMuted)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(m.id)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _AddMealSheet extends StatefulWidget {
  final Future<void> Function(String name, int? cal, double? carbs, double? protein, double? fat, {String? altName, String? notes}) onSubmit;
  const _AddMealSheet({required this.onSubmit});

  @override
  State<_AddMealSheet> createState() => _AddMealSheetState();
}

class _AddMealSheetState extends State<_AddMealSheet> {
  final _nameController = TextEditingController();
  final _altNameController = TextEditingController();
  final _calController = TextEditingController();
  final _carbsController = TextEditingController();
  final _proteinController = TextEditingController();
  final _fatController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _altNameController.dispose();
    _calController.dispose();
    _carbsController.dispose();
    _proteinController.dispose();
    _fatController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
              Text(context.t('food.log_meal'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              TextField(controller: _nameController, autofocus: true, decoration: InputDecoration(labelText: context.t('food.name'))),
              const SizedBox(height: 14),
              TextField(controller: _altNameController, decoration: InputDecoration(labelText: context.t('food.alt_name'))),
              const SizedBox(height: 14),
              TextField(controller: _calController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('food.calories'))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: TextField(controller: _carbsController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${context.t('food.carbs')} (g)'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _proteinController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${context.t('food.protein')} (g)'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _fatController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${context.t('food.fat')} (g)'))),
                ],
              ),
              const SizedBox(height: 14),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('food.notes')), maxLines: 2),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final name = _nameController.text.trim();
                    if (name.isEmpty) return;
                    await widget.onSubmit(
                      name,
                      int.tryParse(_calController.text.trim()),
                      double.tryParse(_carbsController.text.trim()),
                      double.tryParse(_proteinController.text.trim()),
                      double.tryParse(_fatController.text.trim()),
                      altName: _altNameController.text.trim().isNotEmpty ? _altNameController.text.trim() : null,
                      notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
                    );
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
