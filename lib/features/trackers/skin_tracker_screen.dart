import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_skin';

class _SkinIssue {
  final String id;
  final String location;
  final bool healing;
  final String notes;
  final DateTime time;

  _SkinIssue({required this.id, required this.location, this.healing = false, this.notes = '', required this.time});

  _SkinIssue markHealing() => _SkinIssue(id: id, location: location, healing: true, notes: notes, time: time);

  Map<String, dynamic> toJson() => {'id': id, 'location': location, 'healing': healing, 'notes': notes, 'time': time.toIso8601String()};
  factory _SkinIssue.fromJson(Map<String, dynamic> j) => _SkinIssue(
        id: j['id'] as String,
        location: j['location'] as String,
        healing: (j['healing'] as bool?) ?? false,
        notes: (j['notes'] as String?) ?? '',
        time: DateTime.parse(j['time'] as String),
      );
}

class SkinTrackerScreen extends StatefulWidget {
  const SkinTrackerScreen({super.key});

  @override
  State<SkinTrackerScreen> createState() => _SkinTrackerScreenState();
}

class _SkinTrackerScreenState extends State<SkinTrackerScreen> {
  List<_SkinIssue> _issues = [];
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
      _issues = raw.map(_SkinIssue.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _issues.map((i) => i.toJson()).toList());

  Future<void> _add(String location, String notes) async {
    setState(() {
      _issues.insert(0, _SkinIssue(id: DateTime.now().microsecondsSinceEpoch.toString(), location: location, notes: notes, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _markHealing(String id) async {
    setState(() => _issues = _issues.map((i) => i.id == id ? i.markHealing() : i).toList());
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _issues.removeWhere((i) => i.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddSkinIssueSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final active = _issues.where((i) => !i.healing).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.healing_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('skin.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),
        OmniCard(
          child: Row(
            children: [
              Icon(active.isEmpty ? Icons.check_circle_outline : Icons.warning_amber_outlined, color: active.isEmpty ? c.statusGood : c.statusWarn, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('skin.active_wounds'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                    Text('${active.length}', style: TextStyle(fontSize: 12.5, color: c.textTertiary)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('skin.add_wound'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('skin.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_issues.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final i in _issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(color: i.healing ? c.statusGood : c.statusWarn, shape: BoxShape.circle),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(i.location, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              if (i.notes.isNotEmpty) Text(i.notes, style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                              Text(
                                '${DateFormat('MMM d').format(i.time)} · ${i.healing ? context.t('skin.healing') : context.t('skin.issues_detected')}',
                                style: TextStyle(fontSize: 11, color: c.textMuted),
                              ),
                            ],
                          ),
                        ),
                        if (!i.healing)
                          TextButton(onPressed: () => _markHealing(i.id), child: Text(context.t('skin.healing'), style: const TextStyle(fontSize: 11.5))),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(i.id)),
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

class _AddSkinIssueSheet extends StatefulWidget {
  final Future<void> Function(String location, String notes) onSubmit;
  const _AddSkinIssueSheet({required this.onSubmit});

  @override
  State<_AddSkinIssueSheet> createState() => _AddSkinIssueSheetState();
}

class _AddSkinIssueSheetState extends State<_AddSkinIssueSheet> {
  final _locationController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _locationController.dispose();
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
            Text(context.t('skin.add_wound'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(controller: _locationController, autofocus: true, decoration: InputDecoration(labelText: context.t('skin.location'))),
            const SizedBox(height: 14),
            TextField(controller: _notesController, maxLines: 2, decoration: InputDecoration(labelText: context.t('common.notes'))),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final loc = _locationController.text.trim();
                  if (loc.isEmpty) return;
                  await widget.onSubmit(loc, _notesController.text.trim());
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
