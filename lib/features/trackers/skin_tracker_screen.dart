import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kWoundsKey = 'omni_skin_wounds';
const _kDailyKey = 'omni_skin_daily';

class _WoundEntry {
  final String id;
  final String date;
  final String location;
  final String type; // cut | blister | ulcer | burn | rash | other
  final double sizeCm;
  final int painLevel; // 1..5
  final bool treated;
  final double healingProgress; // 0..100
  final String notes;

  _WoundEntry({
    required this.id,
    required this.date,
    required this.location,
    required this.type,
    required this.sizeCm,
    required this.painLevel,
    required this.treated,
    required this.healingProgress,
    this.notes = '',
  });

  _WoundEntry copyWith({double? healingProgress, bool? treated}) => _WoundEntry(
        id: id,
        date: date,
        location: location,
        type: type,
        sizeCm: sizeCm,
        painLevel: painLevel,
        treated: treated ?? this.treated,
        healingProgress: healingProgress ?? this.healingProgress,
        notes: notes,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'location': location,
        'type': type,
        'sizeCm': sizeCm,
        'painLevel': painLevel,
        'treated': treated,
        'healingProgress': healingProgress,
        'notes': notes,
      };

  factory _WoundEntry.fromJson(Map<String, dynamic> j) => _WoundEntry(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString()).toString(),
        date: (j['date'] ?? DateTime.now().toIso8601String().split('T')[0]).toString(),
        location: (j['location'] ?? 'Torso').toString(),
        type: (j['type'] as String?) ?? 'cut',
        sizeCm: (j['sizeCm'] ?? j['size'] ?? 0.0) is num ? (j['sizeCm'] ?? j['size'] ?? 0.0).toDouble() : 0.0,
        painLevel: ((j['painLevel'] as num?)?.toInt() ?? 3).clamp(1, 5),
        treated: (j['treated'] as bool?) ?? false,
        healingProgress: ((j['healingProgress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 100.0),
        notes: (j['notes'] as String?) ?? '',
      );
}

class _DailyCheck {
  final String id;
  final String date;
  final bool feetChecked;
  final bool moisturizerApplied;
  final bool sunscreenApplied;
  final bool suspiciousMole;
  final bool drySkin;
  final bool itching;
  final String notes;

  _DailyCheck({
    required this.id,
    required this.date,
    this.feetChecked = false,
    this.moisturizerApplied = false,
    this.sunscreenApplied = false,
    this.suspiciousMole = false,
    this.drySkin = false,
    this.itching = false,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'feetChecked': feetChecked,
        'moisturizerApplied': moisturizerApplied,
        'sunscreenApplied': sunscreenApplied,
        'suspiciousMole': suspiciousMole,
        'drySkin': drySkin,
        'itching': itching,
        'notes': notes,
      };

  factory _DailyCheck.fromJson(Map<String, dynamic> j) => _DailyCheck(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString()).toString(),
        date: (j['date'] ?? DateTime.now().toIso8601String().split('T')[0]).toString(),
        feetChecked: (j['feetChecked'] as bool?) ?? false,
        moisturizerApplied: (j['moisturizerApplied'] as bool?) ?? false,
        sunscreenApplied: (j['sunscreenApplied'] as bool?) ?? false,
        suspiciousMole: (j['suspiciousMole'] as bool?) ?? false,
        drySkin: (j['drySkin'] as bool?) ?? false,
        itching: (j['itching'] as bool?) ?? false,
        notes: (j['notes'] as String?) ?? '',
      );
}

class SkinTrackerScreen extends StatefulWidget {
  const SkinTrackerScreen({super.key});

  @override
  State<SkinTrackerScreen> createState() => _SkinTrackerScreenState();
}

class _SkinTrackerScreenState extends State<SkinTrackerScreen> {
  List<_WoundEntry> _wounds = [];
  List<_DailyCheck> _dailyChecks = [];
  bool _loaded = false;
  String _activeTab = 'wounds';

  final List<String> _locations = const [
    'Foot (Left)', 'Foot (Right)', 'Leg (Left)', 'Leg (Right)',
    'Hand (Left)', 'Hand (Right)', 'Arm (Left)', 'Arm (Right)',
    'Torso', 'Back', 'Face', 'Neck', 'Scalp'
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await LocalStore.instance.init();
      final rawWounds = LocalStore.instance.getList(_kWoundsKey);
      final rawDaily = LocalStore.instance.getList(_kDailyKey);

      if (mounted) {
        setState(() {
          _wounds = rawWounds.map(_WoundEntry.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
          _dailyChecks = rawDaily.map(_DailyCheck.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _wounds = [];
          _dailyChecks = [];
          _loaded = true;
        });
      }
    }
  }

  Future<void> _persistWounds() => LocalStore.instance.setList(_kWoundsKey, _wounds.map((w) => w.toJson()).toList());
  Future<void> _persistDaily() => LocalStore.instance.setList(_kDailyKey, _dailyChecks.map((d) => d.toJson()).toList());

  int get _footCheckStreak {
    var streak = 0;
    final sorted = [..._dailyChecks]..sort((a, b) => b.date.compareTo(a.date));
    for (final c in sorted) {
      if (c.feetChecked) streak++;
      else break;
    }
    return streak;
  }

  Future<void> _updateWoundProgress(String id, double progress) async {
    setState(() {
      _wounds = _wounds.map((w) => w.id == id ? w.copyWith(healingProgress: progress, treated: progress >= 100 ? true : w.treated) : w).toList();
    });
    await _persistWounds();
  }

  Future<void> _addWound(String location, String type, double size, int pain, String notes) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    setState(() {
      _wounds.insert(
        0,
        _WoundEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          date: today,
          location: location,
          type: type,
          sizeCm: size,
          painLevel: pain,
          treated: false,
          healingProgress: 0,
          notes: notes,
        ),
      );
    });
    await _persistWounds();
  }

  Future<void> _saveDailyCheck(bool feet, bool moist, bool sun, bool mole, bool dry, bool itch, String notes) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final existing = _dailyChecks.where((d) => d.date == today).firstOrNull;

    final updated = _DailyCheck(
      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      date: today,
      feetChecked: feet,
      moisturizerApplied: moist,
      sunscreenApplied: sun,
      suspiciousMole: mole,
      drySkin: dry,
      itching: itch,
      notes: notes,
    );

    setState(() {
      _dailyChecks.removeWhere((d) => d.date == today);
      _dailyChecks.insert(0, updated);
    });
    await _persistDaily();
  }

  Future<void> _deleteWound(String id) async {
    setState(() => _wounds.removeWhere((w) => w.id == id));
    await _persistWounds();
  }

  void _openAddWoundSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddWoundSheet(locations: _locations, onSubmit: _addWound),
    );
  }

  void _openDailyCheckSheet() {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final existing = _dailyChecks.where((d) => d.date == today).firstOrNull;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DailyCheckSheet(existing: existing, onSubmit: _saveDailyCheck),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('skin.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final activeWounds = _wounds.where((w) => w.healingProgress < 100).toList();

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('skin.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: OmniCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('skin.active_wounds'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text('${activeWounds.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: activeWounds.isNotEmpty ? c.statusBad : c.statusGood)),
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
                        Text(context.t('skin.foot_check_streak'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text(context.t('common.days_count', {'count': '$_footCheckStreak'}), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.brand)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Tab switch
            Row(
              children: [
                ChoiceChip(
                  label: Text(context.t('skin.wounds')),
                  selected: _activeTab == 'wounds',
                  onSelected: (_) => setState(() => _activeTab = 'wounds'),
                  selectedColor: c.brand,
                  labelStyle: TextStyle(color: _activeTab == 'wounds' ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600),
                  backgroundColor: c.bgTertiary,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(context.t('skin.daily_care')),
                  selected: _activeTab == 'daily',
                  onSelected: (_) => setState(() => _activeTab = 'daily'),
                  selectedColor: c.brand,
                  labelStyle: TextStyle(color: _activeTab == 'daily' ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600),
                  backgroundColor: c.bgTertiary,
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_activeTab == 'wounds') ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(onPressed: _openAddWoundSheet, icon: const Icon(Icons.add_location_alt_outlined, size: 18), label: Text(context.t('skin.add_wound'))),
              ),
              const SizedBox(height: 18),
              if (_wounds.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: Text(context.t('skin.no_wounds'), style: TextStyle(color: c.textMuted))),
                )
              else
                for (final w in _wounds)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OmniCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: w.healingProgress >= 100 ? c.statusGood : c.statusWarn, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('${context.t('skin.locations.${w.location.toLowerCase()}')} · ${context.t('skin.wound_types.${w.type}').toUpperCase()}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary)),
                              ),
                              IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _deleteWound(w.id)),
                            ],
                          ),
                          Text(context.t('skin.wound_summary', {'size': '${w.sizeCm}', 'pain': '${w.painLevel}', 'date': w.date}), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(context.t('skin.healing_summary', {'percent': '${w.healingProgress.round()}'}), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textSecondary)),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), activeTrackColor: c.brand, inactiveTrackColor: c.border),
                                  child: Slider(
                                    value: w.healingProgress,
                                    min: 0,
                                    max: 100,
                                    divisions: 20,
                                    onChanged: (v) => _updateWoundProgress(w.id, v),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(onPressed: _openDailyCheckSheet, icon: const Icon(Icons.check_circle_outline, size: 18), label: Text(context.t('skin.log_today'))),
              ),
              const SizedBox(height: 18),
              if (_dailyChecks.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: Text(context.t('skin.no_daily'), style: TextStyle(color: c.textMuted))),
                )
              else
                for (final d in _dailyChecks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OmniCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('skin.checklist_date', {'date': d.date}), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (d.feetChecked) Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: c.statusGood.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4)), child: Text(context.t('skin.feet_checked'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.statusGood))),
                              if (d.moisturizerApplied) Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(4)), child: Text(context.t('skin.moisturizer_short'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.brand))),
                              if (d.sunscreenApplied) Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(4)), child: Text(context.t('skin.sunscreen_short'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.brand))),
                              if (d.suspiciousMole || d.drySkin || d.itching) Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: c.statusWarn.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4)), child: Text(context.t('skin.issues_flagged'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.statusWarn))),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AddWoundSheet extends StatefulWidget {
  final List<String> locations;
  final Future<void> Function(String location, String type, double size, int pain, String notes) onSubmit;

  const _AddWoundSheet({required this.locations, required this.onSubmit});

  @override
  State<_AddWoundSheet> createState() => _AddWoundSheetState();
}

class _AddWoundSheetState extends State<_AddWoundSheet> {
  late String _location;
  String _type = 'cut';
  final _sizeController = TextEditingController(text: '1.0');
  int _pain = 3;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _location = widget.locations.first;
  }

  @override
  void dispose() {
    _sizeController.dispose();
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
              Text(context.t('skin.add_wound'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                value: _location,
                decoration: InputDecoration(labelText: context.t('skin.select_location')),
                items: widget.locations.map((loc) => DropdownMenuItem(value: loc, child: Text(context.t('skin.locations.${loc.toLowerCase()}')))).toList(),
                onChanged: (v) => setState(() => _location = v ?? _location),
              ),
              const SizedBox(height: 14),

              Text(context.t('skin.wound_type'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final t in ['cut', 'blister', 'ulcer', 'burn', 'rash', 'other'])
                    ChoiceChip(
                      label: Text(context.t('skin.wound_types.$t').toUpperCase()),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _type == t ? c.brandInk : c.textSecondary, fontSize: 11),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(child: TextField(controller: _sizeController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: context.t('skin.size')))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('skin.pain_level_value', {'pain': '$_pain'}), style: TextStyle(fontSize: 12, color: c.textSecondary)),
                        Slider(value: _pain.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setState(() => _pain = v.round())),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('common.notes'))),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final size = double.tryParse(_sizeController.text.trim()) ?? 1.0;
                    await widget.onSubmit(_location, _type, size, _pain, _notesController.text.trim());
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

class _DailyCheckSheet extends StatefulWidget {
  final _DailyCheck? existing;
  final Future<void> Function(bool feet, bool moist, bool sun, bool mole, bool dry, bool itch, String notes) onSubmit;

  const _DailyCheckSheet({this.existing, required this.onSubmit});

  @override
  State<_DailyCheckSheet> createState() => _DailyCheckSheetState();
}

class _DailyCheckSheetState extends State<_DailyCheckSheet> {
  bool _feet = true;
  bool _moist = true;
  bool _sun = false;
  bool _mole = false;
  bool _dry = false;
  bool _itch = false;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      _feet = widget.existing!.feetChecked;
      _moist = widget.existing!.moisturizerApplied;
      _sun = widget.existing!.sunscreenApplied;
      _mole = widget.existing!.suspiciousMole;
      _dry = widget.existing!.drySkin;
      _itch = widget.existing!.itching;
      _notesController.text = widget.existing!.notes;
    }
  }

  @override
  void dispose() {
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
              Text(context.t('skin.daily_care'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              CheckboxListTile(title: Text(context.t('skin.inspected_feet')), value: _feet, onChanged: (v) => setState(() => _feet = v ?? false)),
              CheckboxListTile(title: Text(context.t('skin.applied_moisturizer')), value: _moist, onChanged: (v) => setState(() => _moist = v ?? false)),
              CheckboxListTile(title: Text(context.t('skin.applied_sunscreen')), value: _sun, onChanged: (v) => setState(() => _sun = v ?? false)),
              const Divider(height: 12),
              CheckboxListTile(title: Text(context.t('skin.noticed_dry_skin')), value: _dry, onChanged: (v) => setState(() => _dry = v ?? false)),
              CheckboxListTile(title: Text(context.t('skin.noticed_itching')), value: _itch, onChanged: (v) => setState(() => _itch = v ?? false)),
              CheckboxListTile(title: Text(context.t('skin.noticed_mole')), value: _mole, onChanged: (v) => setState(() => _mole = v ?? false)),

              const SizedBox(height: 10),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('common.notes'))),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    await widget.onSubmit(_feet, _moist, _sun, _mole, _dry, _itch, _notesController.text.trim());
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
