import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_reproductive_cycles';
const _kFlowLevels = ['light', 'medium', 'heavy'];

class _Cycle {
  final String id;
  final DateTime startDate;
  final int durationDays;
  final String flow;
  final bool discomfort;
  final DateTime loggedAt;

  _Cycle({required this.id, required this.startDate, required this.durationDays, required this.flow, this.discomfort = false, required this.loggedAt});

  Map<String, dynamic> toJson() => {
        'id': id,
        'startDate': startDate.toIso8601String(),
        'durationDays': durationDays,
        'flow': flow,
        'discomfort': discomfort,
        'loggedAt': loggedAt.toIso8601String(),
      };

  factory _Cycle.fromJson(Map<String, dynamic> j) => _Cycle(
        id: j['id'] as String,
        startDate: DateTime.parse(j['startDate'] as String),
        durationDays: (j['durationDays'] as num).toInt(),
        flow: j['flow'] as String,
        discomfort: (j['discomfort'] as bool?) ?? false,
        loggedAt: DateTime.parse(j['loggedAt'] as String),
      );
}

class ReproductiveTrackerScreen extends StatefulWidget {
  const ReproductiveTrackerScreen({super.key});

  @override
  State<ReproductiveTrackerScreen> createState() => _ReproductiveTrackerScreenState();
}

class _ReproductiveTrackerScreenState extends State<ReproductiveTrackerScreen> {
  List<_Cycle> _cycles = [];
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
      _cycles = raw.map(_Cycle.fromJson).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _cycles.map((c) => c.toJson()).toList());

  Future<void> _add(DateTime start, int duration, String flow, bool discomfort) async {
    setState(() {
      _cycles.insert(0, _Cycle(id: DateTime.now().microsecondsSinceEpoch.toString(), startDate: start, durationDays: duration, flow: flow, discomfort: discomfort, loggedAt: DateTime.now()));
      _cycles.sort((a, b) => b.startDate.compareTo(a.startDate));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _cycles.removeWhere((c) => c.id == id));
    await _persist();
  }

  int? get _currentCycleDay {
    if (_cycles.isEmpty) return null;
    return DateTime.now().difference(_cycles.first.startDate).inDays + 1;
  }

  double? get _avgCycleLength {
    if (_cycles.length < 2) return null;
    final sorted = [..._cycles]..sort((a, b) => a.startDate.compareTo(b.startDate));
    var totalGap = 0;
    for (var i = 1; i < sorted.length; i++) {
      totalGap += sorted[i].startDate.difference(sorted[i - 1].startDate).inDays;
    }
    return totalGap / (sorted.length - 1);
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddCycleSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final avg = _avgCycleLength;
    final currentDay = _currentCycleDay;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.favorite_border, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('reproductive.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('reproductive.cycle_day'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(currentDay == null ? context.t('common.no_data') : '$currentDay', style: TextStyle(fontSize: currentDay == null ? 13 : 22, fontWeight: FontWeight.w800, color: currentDay == null ? c.textMuted : c.textPrimary)),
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
                    Text(context.t('reproductive.avg_cycle'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(avg == null ? context.t('common.no_data') : '${avg.toStringAsFixed(0)} ${context.t('common.days')}', style: TextStyle(fontSize: avg == null ? 13 : 18, fontWeight: FontWeight.w800, color: avg == null ? c.textMuted : c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('reproductive.log_today'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('reproductive.cycle_history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_cycles.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('reproductive.no_cycles'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final cyc in _cycles)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${DateFormat('MMM d, y').format(cyc.startDate)} · ${cyc.durationDays} ${context.t('common.days')}',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary),
                              ),
                              Row(
                                children: [
                                  Text('${context.t('reproductive.flow_intensity')}: ${context.t('reproductive.${cyc.flow}')}', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                                  if (cyc.discomfort) ...[
                                    const SizedBox(width: 6),
                                    Container(width: 6, height: 6, decoration: BoxDecoration(color: c.statusWarn, shape: BoxShape.circle)),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(cyc.id)),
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

class _AddCycleSheet extends StatefulWidget {
  final Future<void> Function(DateTime start, int duration, String flow, bool discomfort) onSubmit;
  const _AddCycleSheet({required this.onSubmit});

  @override
  State<_AddCycleSheet> createState() => _AddCycleSheetState();
}

class _AddCycleSheetState extends State<_AddCycleSheet> {
  DateTime _startDate = DateTime.now();
  final _durationController = TextEditingController(text: '5');
  String _flow = 'medium';
  bool _discomfort = false;

  @override
  void dispose() {
    _durationController.dispose();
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
              Text(context.t('reproductive.add_cycle'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(context: context, initialDate: _startDate, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (picked != null) setState(() => _startDate = picked);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(border: Border.all(color: c.borderMedium), borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 16, color: c.textSecondary),
                      const SizedBox(width: 10),
                      Text('${context.t('reproductive.start_date')}: ${DateFormat('MMM d, y').format(_startDate)}', style: TextStyle(fontSize: 14, color: c.textPrimary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _durationController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: '${context.t('reproductive.duration')} (${context.t('common.days')})'),
              ),
              const SizedBox(height: 14),
              Text(context.t('reproductive.flow_intensity'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final f in _kFlowLevels)
                    ChoiceChip(
                      label: Text(context.t('reproductive.$f')),
                      selected: _flow == f,
                      onSelected: (_) => setState(() => _flow = f),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _flow == f ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('reproductive.experienced_discomfort'), style: TextStyle(fontSize: 13.5, color: c.textPrimary)),
                value: _discomfort,
                activeColor: c.brand,
                onChanged: (v) => setState(() => _discomfort = v),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final duration = int.tryParse(_durationController.text.trim()) ?? 5;
                    await widget.onSubmit(_startDate, duration, _flow, _discomfort);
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
