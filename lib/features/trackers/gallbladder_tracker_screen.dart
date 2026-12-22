import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_gallbladder';

class _GallbladderEntry {
  final String id;
  final String date;
  final int ruqPain; // 1..5
  final String fattyTolerance; // good | bloated | nausea
  final String stoolColor; // normal | pale | clay
  final bool tudcaOrOxBile;
  final String? notes;

  _GallbladderEntry({
    required this.id,
    required this.date,
    required this.ruqPain,
    required this.fattyTolerance,
    required this.stoolColor,
    required this.tudcaOrOxBile,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'ruqPain': ruqPain,
        'fattyTolerance': fattyTolerance,
        'stoolColor': stoolColor,
        'tudcaOrOxBile': tudcaOrOxBile,
        'notes': notes,
      };

  factory _GallbladderEntry.fromJson(Map<String, dynamic> j) => _GallbladderEntry(
        id: j['id'] as String,
        date: (j['date'] as String?) ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
        ruqPain: (j['ruqPain'] as num?)?.toInt() ?? 1,
        fattyTolerance: (j['fattyTolerance'] as String?) ?? 'good',
        stoolColor: (j['stoolColor'] as String?) ?? 'normal',
        tudcaOrOxBile: (j['tudcaOrOxBile'] as bool?) ?? false,
        notes: j['notes'] as String?,
      );
}

class GallbladderTrackerScreen extends StatefulWidget {
  const GallbladderTrackerScreen({super.key});

  @override
  State<GallbladderTrackerScreen> createState() => _GallbladderTrackerScreenState();
}

class _GallbladderTrackerScreenState extends State<GallbladderTrackerScreen> {
  List<_GallbladderEntry> _entries = [];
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
      _entries = raw.map(_GallbladderEntry.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _saveEntry(_GallbladderEntry entry) async {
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

  void _openAddSheet({_GallbladderEntry? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddGallbladderSheet(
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
              child: Icon(Icons.water_drop_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('organs.gallbladder'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
            label: Text(todayLog != null ? context.t('common.edit_log_for', {'date': _selectedDate}) : context.t('gallbladder.add_log_for', {'date': _selectedDate})),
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
                Text(context.t('gallbladder.ruq_tolerance_summary', {'pain': '${todayLog.ruqPain}', 'tolerance': context.t('gallbladder.tolerance.${todayLog.fattyTolerance}')}), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                Text(context.t('gallbladder.stool_support_summary', {'color': context.t('gallbladder.stool.${todayLog.stoolColor}'), 'support': todayLog.tudcaOrOxBile ? context.t('gallbladder.support_active') : context.t('common.none')}), style: TextStyle(fontSize: 12, color: c.textTertiary)),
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
                              Text(context.t('gallbladder.history_ruq_pain', {'date': '${e.date}', 'pain': '${e.ruqPain}', 'tolerance': context.t('gallbladder.tolerance.${e.fattyTolerance}')}), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              Text(context.t('gallbladder.history_stool_support', {'color': context.t('gallbladder.stool.${e.stoolColor}'), 'support': e.tudcaOrOxBile ? context.t('common.yes') : context.t('common.no')}), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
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

class _AddGallbladderSheet extends StatefulWidget {
  final String selectedDate;
  final _GallbladderEntry? existing;
  final Future<void> Function(_GallbladderEntry entry) onSubmit;

  const _AddGallbladderSheet({required this.selectedDate, this.existing, required this.onSubmit});

  @override
  State<_AddGallbladderSheet> createState() => _AddGallbladderSheetState();
}

class _AddGallbladderSheetState extends State<_AddGallbladderSheet> {
  int _ruqPain = 1;
  String _fattyTolerance = 'good';
  String _stoolColor = 'normal';
  bool _tudcaOrOxBile = false;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _ruqPain = e.ruqPain;
      _fattyTolerance = e.fattyTolerance;
      _stoolColor = e.stoolColor;
      _tudcaOrOxBile = e.tudcaOrOxBile;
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
              Text(context.t('gallbladder.log_title_date', {'date': widget.selectedDate}), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              Text(context.t('gallbladder.ruq_pain_slider', {'pain': '$_ruqPain'}), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              Slider(value: _ruqPain.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setState(() => _ruqPain = v.round())),
              const SizedBox(height: 14),

              Text(context.t('gallbladder.fatty_meal_tolerance'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final t in ['good', 'bloated', 'nausea'])
                    ChoiceChip(
                      label: Text(context.t('gallbladder.tolerance.$t').toUpperCase()),
                      selected: _fattyTolerance == t,
                      onSelected: (_) => setState(() => _fattyTolerance = t),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _fattyTolerance == t ? c.brandInk : c.textSecondary, fontSize: 11),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              Text(context.t('gallbladder.stool_color'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final sc in ['normal', 'pale', 'clay'])
                    ChoiceChip(
                      label: Text(context.t('gallbladder.stool.$sc').toUpperCase()),
                      selected: _stoolColor == sc,
                      onSelected: (_) => setState(() => _stoolColor = sc),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _stoolColor == sc ? c.brandInk : c.textSecondary, fontSize: 11),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('gallbladder.took_tudca')),
                value: _tudcaOrOxBile,
                onChanged: (v) => setState(() => _tudcaOrOxBile = v ?? false),
              ),

              const SizedBox(height: 14),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('common.notes')), maxLines: 2),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final entry = _GallbladderEntry(
                      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                      date: widget.selectedDate,
                      ruqPain: _ruqPain,
                      fattyTolerance: _fattyTolerance,
                      stoolColor: _stoolColor,
                      tudcaOrOxBile: _tudcaOrOxBile,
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
