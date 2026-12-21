import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_hearing';
const _kResults = ['normal', 'mild_loss', 'moderate_loss', 'severe_loss'];

class _HearingTest {
  final String id;
  final String leftResult;
  final String rightResult;
  final String audiologist;
  final bool tinnitus;
  final DateTime date;

  _HearingTest({
    required this.id,
    required this.leftResult,
    required this.rightResult,
    this.audiologist = '',
    this.tinnitus = false,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'leftResult': leftResult,
        'rightResult': rightResult,
        'audiologist': audiologist,
        'tinnitus': tinnitus,
        'date': date.toIso8601String(),
      };

  factory _HearingTest.fromJson(Map<String, dynamic> j) => _HearingTest(
        id: j['id'] as String,
        leftResult: j['leftResult'] as String,
        rightResult: j['rightResult'] as String,
        audiologist: (j['audiologist'] as String?) ?? '',
        tinnitus: (j['tinnitus'] as bool?) ?? false,
        date: DateTime.parse(j['date'] as String),
      );
}

class HearingTrackerScreen extends StatefulWidget {
  const HearingTrackerScreen({super.key});

  @override
  State<HearingTrackerScreen> createState() => _HearingTrackerScreenState();
}

class _HearingTrackerScreenState extends State<HearingTrackerScreen> {
  List<_HearingTest> _tests = [];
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
      _tests = raw.map(_HearingTest.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _tests.map((t) => t.toJson()).toList());

  Future<void> _add(String left, String right, String audiologist, bool tinnitus) async {
    setState(() {
      _tests.insert(0, _HearingTest(id: DateTime.now().microsecondsSinceEpoch.toString(), leftResult: left, rightResult: right, audiologist: audiologist, tinnitus: tinnitus, date: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _tests.removeWhere((t) => t.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddHearingTestSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.hearing_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('hearing.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('hearing.add_test'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('hearing.hearing_tests'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_tests.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('hearing.no_recent_test'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final t in _tests)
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
                              Row(
                                children: [
                                  Expanded(child: Text('${context.t('hearing.left_ear')}: ${context.t('hearing.${t.leftResult}')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary))),
                                ],
                              ),
                              Row(
                                children: [
                                  Expanded(child: Text('${context.t('hearing.right_ear')}: ${context.t('hearing.${t.rightResult}')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary))),
                                ],
                              ),
                              if (t.tinnitus)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(color: c.statusWarn.withOpacity(0.14), borderRadius: BorderRadius.circular(8)),
                                    child: Text(context.t('hearing.tinnitus'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.statusWarn)),
                                  ),
                                ),
                              if (t.audiologist.isNotEmpty) Text(t.audiologist, style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                              Text(DateFormat('MMM d, y').format(t.date), style: TextStyle(fontSize: 11, color: c.textMuted)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(t.id)),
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

class _AddHearingTestSheet extends StatefulWidget {
  final Future<void> Function(String left, String right, String audiologist, bool tinnitus) onSubmit;
  const _AddHearingTestSheet({required this.onSubmit});

  @override
  State<_AddHearingTestSheet> createState() => _AddHearingTestSheetState();
}

class _AddHearingTestSheetState extends State<_AddHearingTestSheet> {
  String _left = 'normal';
  String _right = 'normal';
  bool _tinnitus = false;
  final _audiologistController = TextEditingController();

  @override
  void dispose() {
    _audiologistController.dispose();
    super.dispose();
  }

  Widget _resultPicker(String label, String value, ValueChanged<String> onChanged, OmniColors c, BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in _kResults)
              ChoiceChip(
                label: Text(context.t('hearing.$r')),
                selected: value == r,
                onSelected: (_) => onChanged(r),
                selectedColor: c.brand,
                labelStyle: TextStyle(color: value == r ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12),
                backgroundColor: c.bgTertiary,
              ),
          ],
        ),
      ],
    );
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
              Text(context.t('hearing.add_test'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              _resultPicker(context.t('hearing.left_ear'), _left, (v) => setState(() => _left = v), c, context),
              const SizedBox(height: 14),
              _resultPicker(context.t('hearing.right_ear'), _right, (v) => setState(() => _right = v), c, context),
              const SizedBox(height: 14),
              TextField(controller: _audiologistController, decoration: InputDecoration(labelText: context.t('hearing.audiologist'))),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('hearing.tinnitus'), style: TextStyle(fontSize: 13.5, color: c.textPrimary)),
                value: _tinnitus,
                activeColor: c.brand,
                onChanged: (v) => setState(() => _tinnitus = v),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    await widget.onSubmit(_left, _right, _audiologistController.text.trim(), _tinnitus);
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
