import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_small_intestine';

class _SmallIntestineEntry {
  final String id;
  final String date;
  final int malabsorptionScore; // 1..5 (bloating, fatigue post-meal)
  final bool abdominalPain;
  final bool brainFog;
  final String? notes;

  _SmallIntestineEntry({
    required this.id,
    required this.date,
    required this.malabsorptionScore,
    required this.abdominalPain,
    required this.brainFog,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'malabsorptionScore': malabsorptionScore,
        'abdominalPain': abdominalPain,
        'brainFog': brainFog,
        'notes': notes,
      };

  factory _SmallIntestineEntry.fromJson(Map<String, dynamic> j) => _SmallIntestineEntry(
        id: j['id'] as String,
        date: (j['date'] as String?) ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
        malabsorptionScore: (j['malabsorptionScore'] as num?)?.toInt() ?? 1,
        abdominalPain: (j['abdominalPain'] as bool?) ?? false,
        brainFog: (j['brainFog'] as bool?) ?? false,
        notes: j['notes'] as String?,
      );
}

class SmallIntestineTrackerScreen extends StatefulWidget {
  const SmallIntestineTrackerScreen({super.key});

  @override
  State<SmallIntestineTrackerScreen> createState() => _SmallIntestineTrackerScreenState();
}

class _SmallIntestineTrackerScreenState extends State<SmallIntestineTrackerScreen> {
  List<_SmallIntestineEntry> _entries = [];
  bool _loaded = false;
  String _selectedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    setState(() {
      _entries = raw.map(_SmallIntestineEntry.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _saveEntry(_SmallIntestineEntry entry) async {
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

  void _openAddSheet({_SmallIntestineEntry? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddSmallIntestineSheet(
        selectedDate: _selectedDate,
        existing: existing,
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
              child: Icon(Icons.waves_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('organs.small_intestine'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _openAddSheet(existing: todayLog),
            icon: const Icon(Icons.add, size: 18),
            label: Text(todayLog != null ? context.t('common.edit_log_for', {'date': _selectedDate}) : context.t('small_intestine.add_log_for', {'date': _selectedDate})),
          ),
        ),
        const SizedBox(height: 22),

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
                const SizedBox(height: 8),
                Text(context.t('small_intestine.malabsorption_summary', {'score': '${todayLog.malabsorptionScore}'}), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                Text(context.t('small_intestine.today_pain_brainfog', {'pain': todayLog.abdominalPain ? context.t('common.yes') : context.t('common.no'), 'fog': todayLog.brainFog ? context.t('common.yes') : context.t('common.no')}), style: TextStyle(fontSize: 12, color: c.textTertiary)),
                if (todayLog.notes != null) ...[
                  const SizedBox(height: 6),
                  Text('"${todayLog.notes}"', style: TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: c.textMuted)),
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
                              Text(context.t('small_intestine.history_malabsorption', {'date': '${e.date}', 'score': '${e.malabsorptionScore}'}), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              Text(context.t('small_intestine.history_pain_brainfog', {'pain': e.abdominalPain ? context.t('common.yes') : context.t('common.no'), 'fog': e.brainFog ? context.t('common.yes') : context.t('common.no')}), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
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

class _AddSmallIntestineSheet extends StatefulWidget {
  final String selectedDate;
  final _SmallIntestineEntry? existing;
  final Future<void> Function(_SmallIntestineEntry entry) onSubmit;

  const _AddSmallIntestineSheet({required this.selectedDate, this.existing, required this.onSubmit});

  @override
  State<_AddSmallIntestineSheet> createState() => _AddSmallIntestineSheetState();
}

class _AddSmallIntestineSheetState extends State<_AddSmallIntestineSheet> {
  int _malabsorptionScore = 1;
  bool _abdominalPain = false;
  bool _brainFog = false;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _malabsorptionScore = e.malabsorptionScore;
      _abdominalPain = e.abdominalPain;
      _brainFog = e.brainFog;
      if (e.notes != null) _notesController.text = e.notes!;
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
              Text(context.t('small_intestine.log_title_date', {'date': widget.selectedDate}), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              Text(context.t('small_intestine.malabsorption_summary', {'score': '$_malabsorptionScore'}), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              Slider(value: _malabsorptionScore.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setState(() => _malabsorptionScore = v.round())),
              const SizedBox(height: 10),

              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('small_intestine.abdominal_discomfort')),
                value: _abdominalPain,
                onChanged: (v) => setState(() => _abdominalPain = v ?? false),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('small_intestine.brain_fog')),
                value: _brainFog,
                onChanged: (v) => setState(() => _brainFog = v ?? false),
              ),

              const SizedBox(height: 14),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('common.notes')), maxLines: 2),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final entry = _SmallIntestineEntry(
                      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                      date: widget.selectedDate,
                      malabsorptionScore: _malabsorptionScore,
                      abdominalPain: _abdominalPain,
                      brainFog: _brainFog,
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
