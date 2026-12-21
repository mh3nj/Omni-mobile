import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_intestines';

class _BowelEntry {
  final String id;
  final int bristolType; // 1-7
  final double? fiberGrams;
  final DateTime time;
  final String notes;

  _BowelEntry({required this.id, required this.bristolType, this.fiberGrams, required this.time, this.notes = ''});

  Map<String, dynamic> toJson() => {
        'id': id,
        'bristolType': bristolType,
        'fiberGrams': fiberGrams,
        'time': time.toIso8601String(),
        'notes': notes,
      };

  factory _BowelEntry.fromJson(Map<String, dynamic> j) => _BowelEntry(
        id: j['id'] as String,
        bristolType: (j['bristolType'] as num).toInt(),
        fiberGrams: j['fiberGrams'] == null ? null : (j['fiberGrams'] as num).toDouble(),
        time: DateTime.parse(j['time'] as String),
        notes: (j['notes'] as String?) ?? '',
      );
}

class IntestinesTrackerScreen extends StatefulWidget {
  const IntestinesTrackerScreen({super.key});

  @override
  State<IntestinesTrackerScreen> createState() => _IntestinesTrackerScreenState();
}

class _IntestinesTrackerScreenState extends State<IntestinesTrackerScreen> {
  List<_BowelEntry> _entries = [];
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
      _entries = raw.map(_BowelEntry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _add(int type, double? fiber, String notes) async {
    setState(() {
      _entries.insert(0, _BowelEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), bristolType: type, fiberGrams: fiber, time: DateTime.now(), notes: notes));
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
      builder: (_) => _AddBowelSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final withFiber = _entries.where((e) => e.fiberGrams != null).toList();
    final avgFiber = withFiber.isEmpty ? null : withFiber.map((e) => e.fiberGrams!).reduce((a, b) => a + b) / withFiber.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.grain_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('intestines.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('common.entries'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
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
                    Text(context.t('intestines.avg_fiber'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(avgFiber == null ? context.t('common.no_data') : '${avgFiber.toStringAsFixed(0)}g',
                        style: TextStyle(fontSize: avgFiber == null ? 13 : 22, fontWeight: FontWeight.w800, color: avgFiber == null ? c.textMuted : c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('intestines.add_log'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('intestines.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('intestines.no_entries'), style: TextStyle(color: c.textMuted))),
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
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(8)),
                          child: Text('${e.bristolType}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.brand)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.t('intestines.type_${e.bristolType}'),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: c.textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(DateFormat('MMM d, HH:mm').format(e.time), style: TextStyle(fontSize: 11, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        if (e.fiberGrams != null) Text('${e.fiberGrams!.toStringAsFixed(0)}g', style: TextStyle(fontSize: 12, color: c.textSecondary)),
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

class _AddBowelSheet extends StatefulWidget {
  final Future<void> Function(int type, double? fiber, String notes) onSubmit;
  const _AddBowelSheet({required this.onSubmit});

  @override
  State<_AddBowelSheet> createState() => _AddBowelSheetState();
}

class _AddBowelSheetState extends State<_AddBowelSheet> {
  int _type = 4;
  final _fiberController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _fiberController.dispose();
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
            Text(context.t('intestines.add_log'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            Text(context.t('intestines.bristol_type'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var t = 1; t <= 7; t++)
                  ChoiceChip(
                    label: Text('$t'),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                    selectedColor: c.brand,
                    labelStyle: TextStyle(color: _type == t ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w700, fontSize: 13),
                    backgroundColor: c.bgTertiary,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(context.t('intestines.type_$_type'), style: TextStyle(fontSize: 12, color: c.textTertiary)),
            const SizedBox(height: 14),
            TextField(
              controller: _fiberController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${context.t('intestines.fiber')} (${context.t('intestines.grams')})'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(labelText: context.t('intestines.notes')),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final fiber = double.tryParse(_fiberController.text.trim());
                  await widget.onSubmit(_type, fiber, _notesController.text.trim());
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('intestines.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
