import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'photo_util.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_hair';

class HairCheckerScreen extends StatefulWidget {
  const HairCheckerScreen({super.key});

  @override
  State<HairCheckerScreen> createState() => _HairCheckerScreenState();
}

class _HairCheckerScreenState extends State<HairCheckerScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _entries = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  String _densityLabel(BuildContext context, dynamic v) {
    const map = {1: 'hair.full', 2: 'hair.slight_thinning', 3: 'hair.moderate_thinning', 4: 'hair.severe_thinning', 5: 'hair.bald'};
    return context.t(map[(v as num?)?.round()] ?? 'hair.full');
  }

  String _sheddingLabel(BuildContext context, dynamic v) {
    const map = {1: 'hair.none', 2: 'hair.minimal', 3: 'hair.moderate', 4: 'hair.heavy', 5: 'hair.severe'};
    return context.t(map[(v as num?)?.round()] ?? 'hair.none');
  }

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    String date = (edit?['date'] ?? todayYmd()).toString();
    int density = (edit?['density'] as num?)?.round() ?? 1;
    int shedding = (edit?['shedding'] as num?)?.round() ?? 1;
    String? photo = edit?['photo']?.toString();
    final treatment = TextEditingController(text: (edit?['treatment'] ?? '').toString());
    final notes = TextEditingController(text: (edit?['notes'] ?? '').toString());

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.colors;
        return StatefulBuilder(builder: (ctx, setSheet) {
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ctx.t(edit != null ? 'common.edit' : 'hair.log_check'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
                        if (p != null) setSheet(() => date = ymd(p));
                      },
                      icon: const Icon(Icons.calendar_today_outlined, size: 15),
                      label: Text(fmtDateShort(ctx, date)),
                    ),
                    const SizedBox(height: 12),
                    Text('${ctx.t('hair.density')}: ${density}/5 · ${_densityLabel(ctx, density)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                    Slider(value: density.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setSheet(() => density = v.round())),
                    Text('${ctx.t('hair.shedding')}: ${shedding}/5 · ${_sheddingLabel(ctx, shedding)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                    Slider(value: shedding.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setSheet(() => shedding = v.round())),
                    const SizedBox(height: 6),
                    PhotoPickerBox(label: ctx.t('foot.upload_photo'), value: photo, onPick: () async {
                      final p = await pickPhotoDataUrl();
                      if (p != null) setSheet(() => photo = p);
                    }, onClear: photo == null ? null : () => setSheet(() => photo = null)),
                    const SizedBox(height: 10),
                    TextField(controller: treatment, decoration: InputDecoration(labelText: ctx.t('hair.treatment'))),
                    const SizedBox(height: 8),
                    TextField(controller: notes, decoration: InputDecoration(labelText: ctx.t('common.notes'))),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          final entry = <String, dynamic>{
                            'id': edit?['id'] ?? newId(),
                            'date': date,
                            'density': density,
                            'shedding': shedding,
                            if (photo != null) 'photo': photo,
                            if (treatment.text.trim().isNotEmpty) 'treatment': treatment.text.trim(),
                            if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim(),
                          };
                          setState(() {
                            _entries.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
                            _entries.insert(0, entry);
                            _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
                          });
                          await _persist();
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        },
                        child: Text(ctx.t('common.save')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
    treatment.dispose();
    notes.dispose();
    if (saved == true) setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  List<Object> _trend(BuildContext context) {
    if (_entries.length < 2) return [context.t('status.stable'), context.colors.textSecondary];
    final cur = ((_entries.first['density'] as num?)?.round() ?? 0);
    final prev = ((_entries[1]['density'] as num?)?.round() ?? 0);
    if (cur < prev) return [context.t('status.improving'), context.colors.statusGood];
    if (cur > prev) return [context.t('status.worsening'), context.colors.statusBad];
    return [context.t('status.stable'), context.colors.textSecondary];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final latest = _entries.isEmpty ? null : _entries.first;
    final trend = _trend(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'hair.title', icon: Icons.content_cut_outlined),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('hair.log_check')))),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('hair.current_status'), value: latest == null ? '—' : context.t('hair.density'), valueKey: null),
          parityStat(context, label: context.t('hair.shedding'), value: latest == null ? '—' : _sheddingLabel(context, latest['shedding'])),
          parityStat(context, label: context.t('hair.total_checks'), value: '${_entries.length}'),
          parityStat(context, label: context.t('hair.last_check'), value: latest == null ? '—' : fmtDateShort(context, (latest['date'] ?? '').toString())),
        ]),
        if (latest != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('${context.t('hair.density')}: ${_densityLabel(context, latest['density'])} (${latest['density']}/5) · ${context.t('hair.shedding')}: ${_sheddingLabel(context, latest['shedding'])} (${latest['shedding']}/5) · ${context.t('hair.treatment')}: ${(latest['treatment'] ?? '').toString().isEmpty ? '—' : latest['treatment']} · ${trend[0]}', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
          ),
        const SizedBox(height: 14),
        Text('${context.t('hair.history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('hair.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            OmniEntryTile(
              title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${_densityLabel(context, e['density'])} · ${_sheddingLabel(context, e['shedding'])}',
              subtitle: '${(e['treatment'] ?? '').toString().isNotEmpty ? '${context.t('hair.treatment')}: ${e['treatment']}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
              photo: e['photo']?.toString(),
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'hair'),
      ],
    );
  }
}
