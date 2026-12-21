import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_hair_checks';
const _kLevels = ['full', 'slight_thinning', 'moderate_thinning', 'severe_thinning', 'bald'];

class _HairCheck {
  final String id;
  final String density;
  final String notes;
  final DateTime time;
  _HairCheck({required this.id, required this.density, this.notes = '', required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'density': density, 'notes': notes, 'time': time.toIso8601String()};
  factory _HairCheck.fromJson(Map<String, dynamic> j) => _HairCheck(
        id: j['id'] as String,
        density: j['density'] as String,
        notes: (j['notes'] as String?) ?? '',
        time: DateTime.parse(j['time'] as String),
      );
}

class HairCheckerScreen extends StatefulWidget {
  const HairCheckerScreen({super.key});

  @override
  State<HairCheckerScreen> createState() => _HairCheckerScreenState();
}

class _HairCheckerScreenState extends State<HairCheckerScreen> {
  List<_HairCheck> _checks = [];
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
      _checks = raw.map(_HairCheck.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _checks.map((c) => c.toJson()).toList());

  Future<void> _add(String density, String notes) async {
    setState(() {
      _checks.insert(0, _HairCheck(id: DateTime.now().microsecondsSinceEpoch.toString(), density: density, notes: notes, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _checks.removeWhere((c) => c.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddHairCheckSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('hair.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final latest = _checks.isEmpty ? null : _checks.first;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('hair.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.content_cut, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('hair.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('hair.current_status'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(latest == null ? context.t('common.no_data') : context.t('hair.${latest.density}'),
                        style: TextStyle(fontSize: latest == null ? 13 : 16, fontWeight: FontWeight.w700, color: latest == null ? c.textMuted : c.textPrimary)),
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
                    Text(context.t('hair.total_checks'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('${_checks.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('hair.log_check'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('hair.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_checks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('hair.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final ch in _checks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.t('hair.${ch.density}'), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              if (ch.notes.isNotEmpty) Text(ch.notes, style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                              Text(DateFormat('MMM d, y').format(ch.time), style: TextStyle(fontSize: 11, color: c.textMuted)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(ch.id)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    ),
      ),
    );
  }
}

class _AddHairCheckSheet extends StatefulWidget {
  final Future<void> Function(String density, String notes) onSubmit;
  const _AddHairCheckSheet({required this.onSubmit});

  @override
  State<_AddHairCheckSheet> createState() => _AddHairCheckSheetState();
}

class _AddHairCheckSheetState extends State<_AddHairCheckSheet> {
  String _density = _kLevels.first;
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
            Text(context.t('hair.log_check'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            Text(context.t('hair.density'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final level in _kLevels)
                  ChoiceChip(
                    label: Text(context.t('hair.$level')),
                    selected: _density == level,
                    onSelected: (_) => setState(() => _density = level),
                    selectedColor: c.brand,
                    labelStyle: TextStyle(color: _density == level ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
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
                  await widget.onSubmit(_density, _notesController.text.trim());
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
