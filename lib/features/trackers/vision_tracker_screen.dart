import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_vision';

const _kSymptoms = ['blurred_vision', 'eye_pain', 'floaters', 'double_vision', 'light_sensitivity'];

class _EyeExam {
  final String id;
  final String doctor;
  final String clinic;
  final List<String> symptoms;
  final DateTime date;

  _EyeExam({required this.id, required this.doctor, this.clinic = '', this.symptoms = const [], required this.date});

  Map<String, dynamic> toJson() => {'id': id, 'doctor': doctor, 'clinic': clinic, 'symptoms': symptoms, 'date': date.toIso8601String()};
  factory _EyeExam.fromJson(Map<String, dynamic> j) => _EyeExam(
        id: j['id'] as String,
        doctor: j['doctor'] as String,
        clinic: (j['clinic'] as String?) ?? '',
        symptoms: List<String>.from((j['symptoms'] as List?) ?? const []),
        date: DateTime.parse(j['date'] as String),
      );
}

class VisionTrackerScreen extends StatefulWidget {
  const VisionTrackerScreen({super.key});

  @override
  State<VisionTrackerScreen> createState() => _VisionTrackerScreenState();
}

class _VisionTrackerScreenState extends State<VisionTrackerScreen> {
  List<_EyeExam> _exams = [];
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
      _exams = raw.map(_EyeExam.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _exams.map((e) => e.toJson()).toList());

  Future<void> _add(String doctor, String clinic, List<String> symptoms) async {
    setState(() {
      _exams.insert(0, _EyeExam(id: DateTime.now().microsecondsSinceEpoch.toString(), doctor: doctor, clinic: clinic, symptoms: symptoms, date: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _exams.removeWhere((e) => e.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddExamSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final last = _exams.isEmpty ? null : _exams.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.visibility_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('vision.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('vision.last_exam'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
              const SizedBox(height: 6),
              Text(
                last == null ? context.t('common.no_data') : DateFormat('MMM d, y').format(last.date),
                style: TextStyle(fontSize: last == null ? 13 : 18, fontWeight: FontWeight.w700, color: last == null ? c.textMuted : c.textPrimary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('vision.add_exam'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('vision.exam_records'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_exams.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('vision.no_exams'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final e in _exams)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.doctor, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                              if (e.clinic.isNotEmpty) Text(e.clinic, style: TextStyle(fontSize: 12, color: c.textTertiary)),
                              if (e.symptoms.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [for (final s in e.symptoms) _SymptomChip(label: context.t('vision.$s'))],
                                  ),
                                ),
                              Text(DateFormat('MMM d, y').format(e.date), style: TextStyle(fontSize: 11, color: c.textMuted)),
                            ],
                          ),
                        ),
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

class _SymptomChip extends StatelessWidget {
  final String label;
  const _SymptomChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.statusWarn.withOpacity(0.14), borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.statusWarn)),
    );
  }
}

class _AddExamSheet extends StatefulWidget {
  final Future<void> Function(String doctor, String clinic, List<String> symptoms) onSubmit;
  const _AddExamSheet({required this.onSubmit});

  @override
  State<_AddExamSheet> createState() => _AddExamSheetState();
}

class _AddExamSheetState extends State<_AddExamSheet> {
  final _doctorController = TextEditingController();
  final _clinicController = TextEditingController();
  final Set<String> _symptoms = {};

  @override
  void dispose() {
    _doctorController.dispose();
    _clinicController.dispose();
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
              Text(context.t('vision.add_exam'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              TextField(controller: _doctorController, autofocus: true, decoration: InputDecoration(labelText: context.t('vision.doctor'))),
              const SizedBox(height: 14),
              TextField(controller: _clinicController, decoration: InputDecoration(labelText: context.t('vision.clinic'))),
              const SizedBox(height: 14),
              Text(context.t('vision.symptoms'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in _kSymptoms)
                    FilterChip(
                      label: Text(context.t('vision.$s')),
                      selected: _symptoms.contains(s),
                      onSelected: (sel) => setState(() => sel ? _symptoms.add(s) : _symptoms.remove(s)),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _symptoms.contains(s) ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final doctor = _doctorController.text.trim();
                    if (doctor.isEmpty) return;
                    await widget.onSubmit(doctor, _clinicController.text.trim(), _symptoms.toList());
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
