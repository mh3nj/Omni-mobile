import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_lungs';

class _LungsEntry {
  final String id;
  final String date;
  final int? oxygenSaturation;
  final int? restingBreathRate;
  final int? exerciseBreathRate;
  final bool breathingExercises;
  final int? exerciseMinutes;
  final List<String> symptoms;
  final String smokingStatus; // none | light | moderate | heavy
  final String coughType; // none | dry | chronic
  final String? notes;

  _LungsEntry({
    required this.id,
    required this.date,
    this.oxygenSaturation,
    this.restingBreathRate,
    this.exerciseBreathRate,
    this.breathingExercises = false,
    this.exerciseMinutes,
    this.symptoms = const [],
    this.smokingStatus = 'none',
    this.coughType = 'none',
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'oxygenSaturation': oxygenSaturation,
        'restingBreathRate': restingBreathRate,
        'exerciseBreathRate': exerciseBreathRate,
        'breathingExercises': breathingExercises,
        'exerciseMinutes': exerciseMinutes,
        'symptoms': symptoms,
        'smokingStatus': smokingStatus,
        'coughType': coughType,
        'notes': notes,
      };

  factory _LungsEntry.fromJson(Map<String, dynamic> j) => _LungsEntry(
        id: j['id'] as String,
        date: (j['date'] as String?) ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
        oxygenSaturation: (j['oxygenSaturation'] as num?)?.toInt(),
        restingBreathRate: (j['restingBreathRate'] as num?)?.toInt(),
        exerciseBreathRate: (j['exerciseBreathRate'] as num?)?.toInt(),
        breathingExercises: (j['breathingExercises'] as bool?) ?? false,
        exerciseMinutes: (j['exerciseMinutes'] as num?)?.toInt(),
        symptoms: List<String>.from((j['symptoms'] as List?) ?? const []),
        smokingStatus: (j['smokingStatus'] as String?) ?? 'none',
        coughType: (j['coughType'] as String?) ?? 'none',
        notes: j['notes'] as String?,
      );
}

class LungsTrackerScreen extends StatefulWidget {
  const LungsTrackerScreen({super.key});

  @override
  State<LungsTrackerScreen> createState() => _LungsTrackerScreenState();
}

class _LungsTrackerScreenState extends State<LungsTrackerScreen> {
  List<_LungsEntry> _entries = [];
  bool _loaded = false;
  String _selectedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

  final List<String> _symptomList = const [
    'Shortness of breath',
    'Chest tightness',
    'Wheezing',
    'Chronic cough',
    'Fatigue',
    'Chest pain',
    'Mucus',
    'Breath exertion',
    'Night sweats',
    'Hoarse voice',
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
      _entries = raw.map(_LungsEntry.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _saveEntry(_LungsEntry entry) async {
    setState(() {
      _entries.removeWhere((e) => e.date == entry.date);
      _entries.insert(0, entry);
      _entries.sort((a, b) => b.date.compareTo(a.date));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  int get _nonSmokingStreak {
    var streak = 0;
    final sorted = [..._entries]..sort((a, b) => b.date.compareTo(a.date));
    for (final e in sorted) {
      if (e.smokingStatus == 'none') streak++;
      else break;
    }
    return streak;
  }

  int get _avgOxygen {
    final o2List = _entries.where((e) => e.oxygenSaturation != null && e.oxygenSaturation! > 0).map((e) => e.oxygenSaturation!).toList();
    if (o2List.isEmpty) return 0;
    return (o2List.reduce((a, b) => a + b) / o2List.length).round();
  }

  void _openAddSheet({_LungsEntry? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddLungsSheet(
        selectedDate: _selectedDate,
        existing: existing,
        symptomList: _symptomList,
        onSubmit: _saveEntry,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    final todayLog = _entries.where((e) => e.date == _selectedDate).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.air_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('organs.lungs'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const Spacer(),
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.tryParse(_selectedDate) ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  setState(() => _selectedDate = DateFormat('yyyy-MM-dd').format(picked));
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: c.bgSecondary, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.border)),
                child: Text(_selectedDate, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textSecondary)),
              ),
            ),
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
                    Text(context.t('lungs.non_smoking_streak'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(context.t('common.days_count', {'count': '$_nonSmokingStreak'}), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.statusGood)),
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
                    Text(context.t('lungs.average_spo2'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(_avgOxygen > 0 ? '$_avgOxygen%' : '—', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.brand)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _openAddSheet(existing: todayLog),
            icon: const Icon(Icons.add, size: 18),
            label: Text(todayLog != null ? context.t('common.edit_log_for', {'date': _selectedDate}) : context.t('lungs.add_log_for', {'date': _selectedDate})),
          ),
        ),
        const SizedBox(height: 22),

        // Today's entry summary card
        if (todayLog != null) ...[
          OmniCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(context.t('common.log_for', {'date': _selectedDate}), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    const Spacer(),
                    IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(todayLog.id)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: c.bgSecondary, borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t('lungs.oxygen_spo2'), style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                            const SizedBox(height: 2),
                            Text(todayLog.oxygenSaturation != null ? '${todayLog.oxygenSaturation}%' : '—', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.brand)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: c.bgSecondary, borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t('lungs.resting_breath'), style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                            const SizedBox(height: 2),
                            Text(todayLog.restingBreathRate != null ? '${todayLog.restingBreathRate} bpm' : '—', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(context.t('lungs.today_smoking_cough', {'smoking': context.t('lungs.smoking.${todayLog.smokingStatus}'), 'cough': context.t('lungs.cough.${todayLog.coughType}')}), style: TextStyle(fontSize: 12, color: c.textSecondary)),
                if (todayLog.symptoms.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final s in todayLog.symptoms)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: c.statusWarn.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4)),
                          child: Text(s, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: c.statusWarn)),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        Text(context.t('common.history_count', {'count': '${_entries.length}'}), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final e in _entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.t('lungs.history_spo2', {'date': '${e.date}', 'value': e.oxygenSaturation != null ? '${e.oxygenSaturation}%' : '—'}), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              Text(context.t('lungs.today_smoking_cough', {'smoking': context.t('lungs.smoking.${e.smokingStatus}'), 'cough': context.t('lungs.cough.${e.coughType}')}), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 17, color: c.textMuted), onPressed: () => _delete(e.id)),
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

class _AddLungsSheet extends StatefulWidget {
  final String selectedDate;
  final _LungsEntry? existing;
  final List<String> symptomList;
  final Future<void> Function(_LungsEntry entry) onSubmit;

  const _AddLungsSheet({required this.selectedDate, this.existing, required this.symptomList, required this.onSubmit});

  @override
  State<_AddLungsSheet> createState() => _AddLungsSheetState();
}

class _AddLungsSheetState extends State<_AddLungsSheet> {
  final _spo2Controller = TextEditingController();
  final _restRateController = TextEditingController();
  final _exRateController = TextEditingController();
  final _exMinController = TextEditingController();
  final _notesController = TextEditingController();
  bool _breathingExercises = false;
  String _smokingStatus = 'none';
  String _coughType = 'none';
  final List<String> _selectedSymptoms = [];

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      if (e.oxygenSaturation != null) _spo2Controller.text = e.oxygenSaturation.toString();
      if (e.restingBreathRate != null) _restRateController.text = e.restingBreathRate.toString();
      if (e.exerciseBreathRate != null) _exRateController.text = e.exerciseBreathRate.toString();
      if (e.exerciseMinutes != null) _exMinController.text = e.exerciseMinutes.toString();
      _breathingExercises = e.breathingExercises;
      _smokingStatus = e.smokingStatus;
      _coughType = e.coughType;
      _selectedSymptoms.addAll(e.symptoms);
      if (e.notes != null) _notesController.text = e.notes!;
    }
  }

  @override
  void dispose() {
    _spo2Controller.dispose();
    _restRateController.dispose();
    _exRateController.dispose();
    _exMinController.dispose();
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
              Text(context.t('lungs.log_title_date', {'date': widget.selectedDate}), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(child: TextField(controller: _spo2Controller, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('lungs.spo2_placeholder')))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _restRateController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('lungs.resting_breath_bpm')))),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: TextField(controller: _exRateController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('lungs.exercise_breath_bpm')))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _exMinController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('lungs.exercise_minutes')))),
                ],
              ),
              const SizedBox(height: 14),

              Text(context.t('lungs.smoking_status'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final st in ['none', 'light', 'moderate', 'heavy'])
                    ChoiceChip(
                      label: Text(st.toUpperCase()),
                      selected: _smokingStatus == st,
                      onSelected: (_) => setState(() => _smokingStatus = st),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _smokingStatus == st ? c.brandInk : c.textSecondary, fontSize: 11),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              Text(context.t('lungs.cough_type'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final ct in ['none', 'dry', 'chronic'])
                    ChoiceChip(
                      label: Text(ct.toUpperCase()),
                      selected: _coughType == ct,
                      onSelected: (_) => setState(() => _coughType = ct),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _coughType == ct ? c.brandInk : c.textSecondary, fontSize: 11),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('lungs.performed_breathing_exercises')),
                value: _breathingExercises,
                onChanged: (v) => setState(() => _breathingExercises = v ?? false),
              ),

              Text(context.t('lungs.symptoms_title'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final s in widget.symptomList)
                    ChoiceChip(
                      label: Text(s),
                      selected: _selectedSymptoms.contains(s),
                      onSelected: (_) {
                        setState(() {
                          if (_selectedSymptoms.contains(s)) _selectedSymptoms.remove(s);
                          else _selectedSymptoms.add(s);
                        });
                      },
                      selectedColor: c.statusWarn,
                      labelStyle: TextStyle(color: _selectedSymptoms.contains(s) ? Colors.white : c.textSecondary, fontSize: 11),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('common.notes')), maxLines: 2),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final entry = _LungsEntry(
                      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                      date: widget.selectedDate,
                      oxygenSaturation: int.tryParse(_spo2Controller.text.trim()),
                      restingBreathRate: int.tryParse(_restRateController.text.trim()),
                      exerciseBreathRate: int.tryParse(_exRateController.text.trim()),
                      breathingExercises: _breathingExercises,
                      exerciseMinutes: int.tryParse(_exMinController.text.trim()),
                      symptoms: _selectedSymptoms,
                      smokingStatus: _smokingStatus,
                      coughType: _coughType,
                      notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
                    );
                    await widget.onSubmit(entry);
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
