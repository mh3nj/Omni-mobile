import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';

const _kStore = 'omni_water';
const _goal = 2000;
const _glass = 250;

class WaterTrackerScreen extends StatefulWidget {
  const WaterTrackerScreen({super.key});

  @override
  State<WaterTrackerScreen> createState() => _WaterTrackerScreenState();
}

class _WaterTrackerScreenState extends State<WaterTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;
  final _customCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    if (mounted) setState(() { _entries = readList(_kStore); _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  int get _todayTotal {
    final today = todayYmd();
    return _entries.where((e) => e['date'] == today).fold<int>(0, (a, e) => a + ((e['amount'] as num?)?.toInt() ?? 0));
  }

  Future<void> _addWater(int amount) async {
    if (amount <= 0) return;
    final entry = {'id': newId(), 'date': todayYmd(), 'amount': amount, 'timestamp': DateTime.now().toIso8601String()};
    setState(() => _entries.insert(0, entry));
    await _persist();
  }

  Future<void> _addCustom() async {
    final n = int.tryParse(_customCtrl.text.trim());
    if (n == null || n <= 0) return;
    await _addWater(n);
    _customCtrl.clear();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'water.delete_confirm')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  Future<void> _edit(Map<String, dynamic> e) async {
    final ctrl = TextEditingController(text: '${e['amount'] ?? ''}');
    final res = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.t('water.edit')),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('water.amount'))),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(context.t('common.cancel'))),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(int.tryParse(ctrl.text.trim())), child: Text(context.t('common.save'))),
        ],
      ),
    );
    ctrl.dispose();
    if (res == null || res <= 0) return;
    setState(() {
      final i = _entries.indexWhere((x) => x['id'] == e['id']);
      if (i >= 0) _entries[i] = {...e, 'amount': res};
    });
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final progress = (_todayTotal / _goal).clamp(0.0, 1.0);
    final today = todayYmd();
    final days = [for (var i = 6; i >= 0; i--) ymd(DateTime.now().subtract(Duration(days: i)))];
    final weekly = {for (final d in days) d: _entries.where((e) => e['date'] == d).fold<int>(0, (a, e) => a + ((e['amount'] as num?)?.toInt() ?? 0))};
    final maxWeekly = weekly.values.fold<int>(0, (a, b) => a > b ? a : b).clamp(500, 1 << 30);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'water.title', icon: Icons.water_drop_outlined),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(context.t('water.today'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary))),
                  Text('$_todayTotal / $_goal ${context.t('water.ml')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.brand)),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: progress, minHeight: 12, backgroundColor: c.bgTertiary, color: c.brand)),
              const SizedBox(height: 8),
              Text('${(progress * 100).round()}% · ${context.t('water.daily_goal')}: $_goal ${context.t('water.ml')}', style: TextStyle(fontSize: 12, color: c.textTertiary)),
              if (_todayTotal >= _goal) Padding(padding: const EdgeInsets.only(top: 6), child: Text('✓ ${context.t('water.goal_achieved')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.statusGood))),
              const SizedBox(height: 12),
              Text(context.t('water.quick_add'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(onPressed: () => _addWater(_glass), label: Text('1 ${context.t('water.glass')} ($_glass${context.t('water.ml')})')),
                  ActionChip(onPressed: () => _addWater(_glass * 2), label: Text('2 ${context.t('water.glasses')} (${_glass * 2}${context.t('water.ml')})')),
                  ActionChip(onPressed: () => _addWater(500), label: Text('${context.t('water.bottle')} (500${context.t('water.ml')})')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: _customCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('water.custom_amount'), suffixText: context.t('water.ml')))),
                  const SizedBox(width: 8),
                  ElevatedButton(onPressed: _addCustom, child: Text(context.t('common.add'))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('water.weekly'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final d in days)
                    Expanded(
                      child: Column(
                        children: [
                          Text('${weekly[d]}', style: TextStyle(fontSize: 9.5, color: c.textTertiary)),
                          const SizedBox(height: 4),
                          Container(
                            height: 54 * ((weekly[d] ?? 0) / maxWeekly).clamp(0.04, 1.0),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(color: d == today ? c.brand : c.brand.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(5)),
                          ),
                          const SizedBox(height: 4),
                          Text(DateFormat('E').format(DateTime.parse(d)), style: TextStyle(fontSize: 9.5, color: c.textTertiary)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('${context.t('water.history')} (${_entries.length} ${context.t('common.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('water.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            Builder(builder: (ctx) {
              final ts = DateTime.tryParse((e['timestamp'] ?? '').toString());
              return parityLogRow(
                ctx,
                title: '${e['amount'] ?? 0} ${ctx.t('water.ml')}',
                subtitle: '${fmtDateShort(ctx, (e['date'] ?? '').toString())}${ts != null ? ' · ${DateFormat('HH:mm').format(ts)}' : ''}',
                onEdit: () => _edit(e),
                onDelete: () => _delete(e),
              );
            }),
        parityTip(context, 'water'),
      ],
    );
  }
}
