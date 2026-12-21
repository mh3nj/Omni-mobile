import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_pills';

class _Medication {
  final String id;
  final String name;
  final String dosage;
  final List<String> times; // "HH:mm"
  final bool active;
  final String notes;

  _Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.times,
    this.active = true,
    this.notes = '',
  });

  _Medication copyWith({bool? active}) =>
      _Medication(id: id, name: name, dosage: dosage, times: times, active: active ?? this.active, notes: notes);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dosage': dosage,
        'times': times,
        'active': active,
        'notes': notes,
      };

  factory _Medication.fromJson(Map<String, dynamic> j) => _Medication(
        id: j['id'] as String,
        name: j['name'] as String,
        dosage: j['dosage'] as String,
        times: List<String>.from(j['times'] as List),
        active: (j['active'] as bool?) ?? true,
        notes: (j['notes'] as String?) ?? '',
      );
}

class PillTrackerScreen extends StatefulWidget {
  const PillTrackerScreen({super.key});

  @override
  State<PillTrackerScreen> createState() => _PillTrackerScreenState();
}

class _PillTrackerScreenState extends State<PillTrackerScreen> {
  List<_Medication> _meds = [];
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
      _meds = raw.map(_Medication.fromJson).toList();
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _meds.map((m) => m.toJson()).toList());

  Future<void> _add(String name, String dosage, List<String> times) async {
    setState(() {
      _meds.add(_Medication(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, dosage: dosage, times: times));
    });
    await _persist();
  }

  Future<void> _toggleActive(String id) async {
    setState(() {
      _meds = _meds.map((m) => m.id == id ? m.copyWith(active: !m.active) : m).toList();
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _meds.removeWhere((m) => m.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddMedicationSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('pill.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('pill.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('pill.add'))),
        ),
        const SizedBox(height: 22),
        if (_meds.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('pill.no_medications'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final m in _meds)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          margin: const EdgeInsets.only(top: 2),
                          decoration: BoxDecoration(
                            color: m.active ? c.bgTertiary : c.bgTertiary.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.medication_outlined, size: 16, color: m.active ? c.brand : c.textMuted),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: m.active ? c.textPrimary : c.textMuted, decoration: m.active ? null : TextDecoration.lineThrough),
                              ),
                              const SizedBox(height: 2),
                              Text(m.dosage, style: TextStyle(fontSize: 12, color: c.textTertiary)),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  for (final t in m.times)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(8)),
                                      child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.textSecondary)),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            Switch(
                              value: m.active,
                              onChanged: (_) => _toggleActive(m.id),
                              activeColor: c.brand,
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, size: 18, color: c.textMuted),
                              onPressed: () => _delete(m.id),
                            ),
                          ],
                        ),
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

class _AddMedicationSheet extends StatefulWidget {
  final Future<void> Function(String name, String dosage, List<String> times) onSubmit;
  const _AddMedicationSheet({required this.onSubmit});

  @override
  State<_AddMedicationSheet> createState() => _AddMedicationSheetState();
}

class _AddMedicationSheetState extends State<_AddMedicationSheet> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final List<TimeOfDay> _times = [const TimeOfDay(hour: 9, minute: 0)];

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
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
            Text(context.t('pill.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              autofocus: true,
              decoration: InputDecoration(labelText: context.t('pill.name_placeholder')),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _dosageController,
              decoration: InputDecoration(labelText: context.t('pill.dosage_placeholder')),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(context.t('pill.daily'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(() => _times.add(const TimeOfDay(hour: 12, minute: 0))),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(context.t('pill.add_time')),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _times.length; i++)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final picked = await showTimePicker(context: context, initialTime: _times[i]);
                      if (picked != null) setState(() => _times[i] = picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(border: Border.all(color: c.borderMedium), borderRadius: BorderRadius.circular(10)),
                      child: Text(_times[i].format(context), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final name = _nameController.text.trim();
                  if (name.isEmpty) return;
                  final dosage = _dosageController.text.trim();
                  final timeStrings = _times.map((t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}').toList();
                  await widget.onSubmit(name, dosage, timeStrings);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('pill.add')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
