import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_pills';
const _kPillLogsKey = 'omni_pill_logs';

class _Medication {
  final String id;
  final String name;
  final String dosage;
  final List<String> times; // "HH:mm"
  final String instructions; // with_food | fasting | bedtime | anytime
  final int totalStock;
  final int remainingStock;
  final bool active;
  final String notes;

  _Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.times,
    this.instructions = 'anytime',
    this.totalStock = 30,
    this.remainingStock = 30,
    this.active = true,
    this.notes = '',
  });

  _Medication copyWith({
    bool? active,
    int? remainingStock,
  }) =>
      _Medication(
        id: id,
        name: name,
        dosage: dosage,
        times: times,
        instructions: instructions,
        totalStock: totalStock,
        remainingStock: remainingStock ?? this.remainingStock,
        active: active ?? this.active,
        notes: notes,
      );

  int get dailyCount => times.isNotEmpty ? times.length : 1;
  int get daysLeft => dailyCount > 0 ? (remainingStock / dailyCount).floor() : 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dosage': dosage,
        'times': times,
        'instructions': instructions,
        'totalStock': totalStock,
        'remainingStock': remainingStock,
        'active': active,
        'notes': notes,
      };

  factory _Medication.fromJson(Map<String, dynamic> j) => _Medication(
        id: j['id'] as String,
        name: j['name'] as String,
        dosage: (j['dosage'] as String?) ?? '',
        times: List<String>.from((j['times'] as List?) ?? const []),
        instructions: (j['instructions'] as String?) ?? 'anytime',
        totalStock: (j['totalStock'] as num?)?.toInt() ?? 30,
        remainingStock: (j['remainingStock'] as num?)?.toInt() ?? 30,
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
  Set<String> _todayTakenIds = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final rawMeds = LocalStore.instance.getList(_kStoreKey);
    final rawLogs = LocalStore.instance.getList(_kPillLogsKey);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    final takenToday = <String>{};
    for (final l in rawLogs) {
      if (l['date'] == today && l['taken'] == true) {
        takenToday.add('${l['medId']}-${l['time']}');
      }
    }

    setState(() {
      _meds = rawMeds.map(_Medication.fromJson).toList();
      _todayTakenIds = takenToday;
      _loaded = true;
    });
  }

  Future<void> _persistMeds() => LocalStore.instance.setList(_kStoreKey, _meds.map((m) => m.toJson()).toList());

  Future<void> _toggleDose(String medId, String timeStr) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final key = '$medId-$timeStr';
    final isTaken = _todayTakenIds.contains(key);

    final rawLogs = LocalStore.instance.getList(_kPillLogsKey);
    final nextLogs = rawLogs.where((l) => !(l['date'] == today && l['medId'] == medId && l['time'] == timeStr)).toList();

    if (!isTaken) {
      nextLogs.add({'date': today, 'medId': medId, 'time': timeStr, 'taken': true, 'timestamp': DateTime.now().toIso8601String()});
    }

    await LocalStore.instance.setList(_kPillLogsKey, nextLogs);

    // Decrement or restore stock
    setState(() {
      if (isTaken) {
        _todayTakenIds.remove(key);
      } else {
        _todayTakenIds.add(key);
      }
      _meds = _meds.map((m) {
        if (m.id == medId) {
          final newStock = isTaken ? m.remainingStock + 1 : (m.remainingStock - 1).clamp(0, 999);
          return m.copyWith(remainingStock: newStock);
        }
        return m;
      }).toList();
    });
    await _persistMeds();
  }

  Future<void> _refillStock(String medId) async {
    final countController = TextEditingController(text: '30');
    final count = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.t('pill.refill_title')),
        content: TextField(
          controller: countController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: context.t('pill.add_stock_count')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(context.t('common.cancel'))),
          ElevatedButton(
            onPressed: () {
              final n = int.tryParse(countController.text.trim()) ?? 30;
              Navigator.of(ctx).pop(n);
            },
            child: Text(context.t('common.save')),
          ),
        ],
      ),
    );
    countController.dispose();
    if (count == null || count <= 0) return;

    setState(() {
      _meds = _meds.map((m) => m.id == medId ? m.copyWith(remainingStock: m.remainingStock + count) : m).toList();
    });
    await _persistMeds();
  }

  Future<void> _addMedication(String name, String dosage, List<String> times, String instructions, int stock) async {
    setState(() {
      _meds.add(_Medication(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        dosage: dosage,
        times: times,
        instructions: instructions,
        totalStock: stock,
        remainingStock: stock,
      ));
    });
    await _persistMeds();
  }

  Future<void> _delete(String id) async {
    setState(() => _meds.removeWhere((m) => m.id == id));
    await _persistMeds();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddMedicationSheet(onSubmit: _addMedication),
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

    final activeMeds = _meds.where((m) => m.active).toList();
    final refillNeeded = _meds.where((m) => m.active && m.daysLeft <= 5).toList();

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('pill.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: OmniCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('pill.active_prescriptions'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text('${activeMeds.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                        Text(context.t('pill.refill_needed'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text('${refillNeeded.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: refillNeeded.isNotEmpty ? c.statusWarn : c.statusGood)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('pill.add'))),
            ),
            const SizedBox(height: 22),

            // Today's schedule checklist
            Text(context.t('pill.today_schedule'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (activeMeds.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text(context.t('pill.no_medications'), style: TextStyle(color: c.textMuted))),
              )
            else
              for (final m in activeMeds)
                for (final timeStr in m.times)
                  Builder(builder: (context) {
                    final key = '${m.id}-$timeStr';
                    final isTaken = _todayTakenIds.contains(key);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OmniCard(
                        onTap: () => _toggleDose(m.id, timeStr),
                        child: Row(
                          children: [
                            Icon(
                              isTaken ? Icons.check_circle_rounded : Icons.circle_outlined,
                              color: isTaken ? c.statusGood : c.borderMedium,
                              size: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: isTaken ? c.textMuted : c.textPrimary,
                                      decoration: isTaken ? TextDecoration.lineThrough : null,
                                    ),
                                  ),
                                  Text(context.t('pill.dosage_at_time', {'dosage': m.dosage, 'time': timeStr}), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: (m.daysLeft <= 5 ? c.statusWarn : c.brand).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${m.remainingStock} left (~${m.daysLeft}d)',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: m.daysLeft <= 5 ? c.statusWarn : c.brand),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
            const SizedBox(height: 22),

            // Active prescriptions overview
            Text(context.t('pill.prescriptions_overview'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            for (final m in _meds)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OmniCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(m.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary)),
                          ),
                          TextButton.icon(
                            onPressed: () => _refillStock(m.id),
                            icon: const Icon(Icons.add_shopping_cart, size: 14),
                            label: Text(context.t('pill.refill')),
                          ),
                          IconButton(icon: Icon(Icons.delete_outline, size: 16, color: c.textMuted), onPressed: () => _delete(m.id)),
                        ],
                      ),
                      Text('${m.dosage} · ${m.instructions}', style: TextStyle(fontSize: 12, color: c.textTertiary)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(context.t('pill.stock_summary', {'remaining': '${m.remainingStock}', 'total': '${m.totalStock}'}), style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                          Text(context.t('pill.days_left', {'count': '${m.daysLeft}'}), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: m.daysLeft <= 5 ? c.statusWarn : c.statusGood)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AddMedicationSheet extends StatefulWidget {
  final Future<void> Function(String name, String dosage, List<String> times, String instructions, int stock) onSubmit;
  const _AddMedicationSheet({required this.onSubmit});

  @override
  State<_AddMedicationSheet> createState() => _AddMedicationSheetState();
}

class _AddMedicationSheetState extends State<_AddMedicationSheet> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _stockController = TextEditingController(text: '30');
  String _instructions = 'anytime';
  final List<TimeOfDay> _times = [const TimeOfDay(hour: 9, minute: 0)];

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _stockController.dispose();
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
              Text(context.t('pill.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              TextField(controller: _nameController, autofocus: true, decoration: InputDecoration(labelText: context.t('pill.name_placeholder'))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: TextField(controller: _dosageController, decoration: InputDecoration(labelText: context.t('pill.dosage_placeholder')))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _stockController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('pill.stock_pills')))),
                ],
              ),
              const SizedBox(height: 14),

              Text(context.t('pill.timing_instructions'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final inst in ['with_food', 'fasting', 'bedtime', 'anytime'])
                    ChoiceChip(
                      label: Text(inst.replaceAll('_', ' ')),
                      selected: _instructions == inst,
                      onSelected: (_) => setState(() => _instructions = inst),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _instructions == inst ? c.brandInk : c.textSecondary, fontSize: 11.5),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Text(context.t('pill.daily'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => setState(() => _times.add(const TimeOfDay(hour: 20, minute: 0))),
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
                    final stock = int.tryParse(_stockController.text.trim()) ?? 30;
                    final timeStrings = _times.map((t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}').toList();

                    await widget.onSubmit(name, dosage, timeStrings, _instructions, stock);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(context.t('pill.add')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
