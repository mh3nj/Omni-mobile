import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_large_intestine';

class _ColonEntry {
  final String id;
  final String date;
  final int bristolType; // 1..7
  final int bloatingSeverity; // 1..5
  final bool abdominalCramping;
  final String? foodTriggers;
  final String? notes;

  _ColonEntry({
    required this.id,
    required this.date,
    required this.bristolType,
    required this.bloatingSeverity,
    required this.abdominalCramping,
    this.foodTriggers,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'bristolType': bristolType,
        'bloatingSeverity': bloatingSeverity,
        'abdominalCramping': abdominalCramping,
        'foodTriggers': foodTriggers,
        'notes': notes,
      };

  factory _ColonEntry.fromJson(Map<String, dynamic> j) => _ColonEntry(
        id: j['id'] as String,
        date: (j['date'] as String?) ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
        bristolType: (j['bristolType'] as num?)?.toInt() ?? 4,
        bloatingSeverity: (j['bloatingSeverity'] as num?)?.toInt() ?? 1,
        abdominalCramping: (j['abdominalCramping'] as bool?) ?? false,
        foodTriggers: j['foodTriggers'] as String?,
        notes: j['notes'] as String?,
      );
}

class LargeIntestineTrackerScreen extends StatefulWidget {
  const LargeIntestineTrackerScreen({super.key});

  @override
  State<LargeIntestineTrackerScreen> createState() => _LargeIntestineTrackerScreenState();
}

class _LargeIntestineTrackerScreenState extends State<LargeIntestineTrackerScreen> {
  List<_ColonEntry> _entries = [];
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
      _entries = raw.map(_ColonEntry.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _saveEntry(_ColonEntry entry) async {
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

  void _openAddSheet({_ColonEntry? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddColonSheet(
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
              child: Icon(Icons.horizontal_rule_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('organs.large_intestine'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
            label: Text(todayLog != null ? context.t('common.edit_log_for', {'date': _selectedDate}) : context.t('large_intestine.add_log_for', {'date': _selectedDate})),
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
                Text(context.t('large_intestine.today_bristol_bloating', {'type': '${todayLog.bristolType}', 'bloating': '${todayLog.bloatingSeverity}'}), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                Text(context.t('large_intestine.today_cramping_triggers', {'cramping': todayLog.abdominalCramping ? context.t('common.yes') : context.t('common.no'), 'triggers': todayLog.foodTriggers ?? context.t('common.none')}), style: TextStyle(fontSize: 12, color: c.textTertiary)),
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
                              Text(context.t('large_intestine.history_bristol', {'date': '${e.date}', 'type': '${e.bristolType}'}), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              Text(context.t('large_intestine.history_bloating_cramping', {'bloating': '${e.bloatingSeverity}', 'cramping': e.abdominalCramping ? context.t('common.yes') : context.t('common.no')}), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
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

class _AddColonSheet extends StatefulWidget {
  final String selectedDate;
  final _ColonEntry? existing;
  final Future<void> Function(_ColonEntry entry) onSubmit;

  const _AddColonSheet({required this.selectedDate, this.existing, required this.onSubmit});

  @override
  State<_AddColonSheet> createState() => _AddColonSheetState();
}

class _AddColonSheetState extends State<_AddColonSheet> {
  int _bristolType = 4;
  int _bloatingSeverity = 1;
  bool _abdominalCramping = false;
  final _triggersController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _bristolType = e.bristolType;
      _bloatingSeverity = e.bloatingSeverity;
      _abdominalCramping = e.abdominalCramping;
      if (e.foodTriggers != null) _triggersController.text = e.foodTriggers!;
      if (e.notes != null) _notesController.text = e.notes!;
    }
  }

  @override
  void dispose() {
    _triggersController.dispose();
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
              Text(context.t('large_intestine.log_title_date', {'date': widget.selectedDate}), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              Text(context.t('large_intestine.bristol_slider', {'type': '$_bristolType'}), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              Slider(value: _bristolType.toDouble(), min: 1, max: 7, divisions: 6, onChanged: (v) => setState(() => _bristolType = v.round())),
              const SizedBox(height: 10),

              Text(context.t('large_intestine.bloating_severity', {'severity': '$_bloatingSeverity'}), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              Slider(value: _bloatingSeverity.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setState(() => _bloatingSeverity = v.round())),
              const SizedBox(height: 10),

              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('large_intestine.cramping_present')),
                value: _abdominalCramping,
                onChanged: (v) => setState(() => _abdominalCramping = v ?? false),
              ),

              const SizedBox(height: 14),
              TextField(controller: _triggersController, decoration: InputDecoration(labelText: context.t('large_intestine.food_triggers_placeholder'))),
              const SizedBox(height: 10),
              TextField(controller: _notesController, decoration: InputDecoration(labelText: context.t('common.notes')), maxLines: 2),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final entry = _ColonEntry(
                      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                      date: widget.selectedDate,
                      bristolType: _bristolType,
                      bloatingSeverity: _bloatingSeverity,
                      abdominalCramping: _abdominalCramping,
                      foodTriggers: _triggersController.text.trim().isNotEmpty ? _triggersController.text.trim() : null,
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
