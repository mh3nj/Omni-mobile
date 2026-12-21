import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_nails';

const _kIssueTypes = ['fungal_infection', 'ingrown_nail', 'infected_cuticle', 'fingernails_trimmed'];

class _NailEntry {
  final String id;
  final String type;
  final bool active;
  final String notes;
  final DateTime time;

  _NailEntry({required this.id, required this.type, this.active = true, this.notes = '', required this.time});

  _NailEntry resolved() => _NailEntry(id: id, type: type, active: false, notes: notes, time: time);

  Map<String, dynamic> toJson() => {'id': id, 'type': type, 'active': active, 'notes': notes, 'time': time.toIso8601String()};
  factory _NailEntry.fromJson(Map<String, dynamic> j) => _NailEntry(
        id: j['id'] as String,
        type: j['type'] as String,
        active: (j['active'] as bool?) ?? true,
        notes: (j['notes'] as String?) ?? '',
        time: DateTime.parse(j['time'] as String),
      );
}

class NailsTrackerScreen extends StatefulWidget {
  const NailsTrackerScreen({super.key});

  @override
  State<NailsTrackerScreen> createState() => _NailsTrackerScreenState();
}

class _NailsTrackerScreenState extends State<NailsTrackerScreen> {
  List<_NailEntry> _entries = [];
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
      _entries = raw.map(_NailEntry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _add(String type, String notes) async {
    setState(() {
      _entries.insert(0, _NailEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), type: type, notes: notes, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _resolve(String id) async {
    setState(() {
      _entries = _entries.map((e) => e.id == id ? e.resolved() : e).toList();
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddNailEntrySheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final activeIssues = _entries.where((e) => e.active && e.type != 'fingernails_trimmed').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.front_hand_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('nails.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('nails.episodes'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('${_entries.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                    Text(context.t('nails.active_fungal'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('${activeIssues.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: activeIssues.isEmpty ? c.textPrimary : c.statusWarn)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('nails.add_care'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('nails.entries'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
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
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(color: e.active && e.type != 'fingernails_trimmed' ? c.statusWarn : c.statusGood, shape: BoxShape.circle),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.t('nails.${e.type}'), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              Text(DateFormat('MMM d, y').format(e.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        if (e.active && e.type != 'fingernails_trimmed')
                          TextButton(onPressed: () => _resolve(e.id), child: Text(context.t('nails.issue_resolved'), style: const TextStyle(fontSize: 11.5))),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(e.id)),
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

class _AddNailEntrySheet extends StatefulWidget {
  final Future<void> Function(String type, String notes) onSubmit;
  const _AddNailEntrySheet({required this.onSubmit});

  @override
  State<_AddNailEntrySheet> createState() => _AddNailEntrySheetState();
}

class _AddNailEntrySheetState extends State<_AddNailEntrySheet> {
  String _type = _kIssueTypes.first;
  final _notesController = TextEditingController();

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 18),
            Text(context.t('nails.add_care'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _kIssueTypes)
                  ChoiceChip(
                    label: Text(context.t('nails.$t')),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                    selectedColor: c.brand,
                    labelStyle: TextStyle(color: _type == t ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
                    backgroundColor: c.bgTertiary,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(controller: _notesController, maxLines: 2, decoration: InputDecoration(labelText: context.t('common.notes'))),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  await widget.onSubmit(_type, _notesController.text.trim());
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('common.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
