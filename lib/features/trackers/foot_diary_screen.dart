import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'photo_util.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_foot_diary';

class FootDiaryScreen extends StatefulWidget {
  const FootDiaryScreen({super.key});

  @override
  State<FootDiaryScreen> createState() => _FootDiaryScreenState();
}

class _FootDiaryScreenState extends State<FootDiaryScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;
  String _date = todayYmd();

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

  Map<String, dynamic>? _entryFor(String date) {
    for (final e in _entries) {
      if (e['date'] == date) return e;
    }
    return null;
  }

  List<Object> _statusMeta(BuildContext context, String s) {
    if (s == 'good') return ['foot.status_good', 'foot.good_message', context.colors.statusGood];
    if (s == 'warning') return ['foot.status_warning', 'foot.warning_message', context.colors.statusWarn];
    return ['foot.status_critical', 'foot.critical_message', context.colors.statusBad];
  }

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final existing = edit ?? _entryFor(_date);
    String? left = existing?['leftPhoto']?.toString();
    String? right = existing?['rightPhoto']?.toString();
    String status = (existing?['status'] ?? 'good').toString();
    final notes = TextEditingController(text: (existing?['notes'] ?? '').toString());

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.colors;
        return StatefulBuilder(builder: (ctx, setSheet) {
          final meta = _statusMeta(ctx, status);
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
                    Text(ctx.t('foot.today_check'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: PhotoPickerBox(label: ctx.t('foot.left_foot'), value: left, onPick: () async {
                          final p = await pickPhotoDataUrl();
                          if (p != null) setSheet(() => left = p);
                        }, onClear: left == null ? null : () => setSheet(() => left = null))),
                        const SizedBox(width: 10),
                        Expanded(child: PhotoPickerBox(label: ctx.t('foot.right_foot'), value: right, onPick: () async {
                          final p = await pickPhotoDataUrl();
                          if (p != null) setSheet(() => right = p);
                        }, onClear: right == null ? null : () => setSheet(() => right = null))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (left == null && right == null) Text(ctx.t('foot.upload_photo'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 12),
                    Text(ctx.t('foot.status_good'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in ['good', 'warning', 'critical'])
                          ChoiceChip(label: Text(ctx.t('foot.status_$s')), selected: status == s, onSelected: (_) => setSheet(() => status = s)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(ctx.t(meta[1] as String), style: TextStyle(fontSize: 12, color: meta[2] as Color)),
                    const SizedBox(height: 10),
                    TextField(controller: notes, decoration: InputDecoration(labelText: ctx.t('common.notes'), hintText: ctx.t('foot.notes_placeholder'))),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (left == null && right == null) return;
                          final entry = <String, dynamic>{
                            'id': existing?['id'] ?? newId(),
                            'date': _date,
                            if (left != null) 'leftPhoto': left,
                            if (right != null) 'rightPhoto': right,
                            if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim(),
                            'status': status,
                          };
                          setState(() {
                            _entries.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
                            _entries.insert(0, entry);
                            _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
                          });
                          await _persist();
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        },
                        child: Text(ctx.t('foot.save')),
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
    notes.dispose();
    if (saved == true) setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final today = _entryFor(_date);
    final good = _entries.where((e) => e['status'] == 'good').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'foot.title', icon: Icons.directions_walk_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('foot.today_check'), value: today == null ? context.t('foot.upload_photo') : context.t('foot.status_${today['status'] ?? 'good'}'), valueColor: today == null ? null : _statusMeta(context, (today['status'] ?? 'good').toString())[2] as Color),
          parityStat(context, label: context.t('common.total'), value: '${_entries.length}'),
          parityStat(context, label: context.t('foot.status_good'), value: '$good'),
          parityStat(context, label: context.t('foot.weekly_overview'), value: '${_entries.where((e) => DateTime.tryParse((e['date'] ?? '').toString())?.isAfter(DateTime.now().subtract(const Duration(days: 7))) ?? false).length}'),
        ]),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(today == null ? context.t('foot.today_check') : context.t('common.edit'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        if (today != null) ...[
          const SizedBox(height: 12),
          Builder(builder: (ctx) {
            final meta = _statusMeta(ctx, (today['status'] ?? 'good').toString());
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: (meta[2] as Color).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: meta[2] as Color)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [Expanded(child: Text(ctx.t(meta[0] as String), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: meta[2] as Color))), IconButton(icon: Icon(Icons.edit_outlined, size: 16, color: c.textMuted), onPressed: () => _openForm(edit: today)), IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(today))]),
                  Text(ctx.t(meta[1] as String), style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
                  if (today['leftPhoto'] != null || today['rightPhoto'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(children: [
                        if (photoProvider(today['leftPhoto']?.toString()) != null) Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image(image: photoProvider(today['leftPhoto']?.toString())!, fit: BoxFit.cover, height: 110))),
                        if (today['leftPhoto'] != null && today['rightPhoto'] != null) const SizedBox(width: 8),
                        if (photoProvider(today['rightPhoto']?.toString()) != null) Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image(image: photoProvider(today['rightPhoto']?.toString())!, fit: BoxFit.cover, height: 110))),
                      ]),
                    ),
                  if ((today['notes'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(today['notes'].toString(), style: TextStyle(fontSize: 12, color: c.textSecondary))),
                ],
              ),
            );
          }),
        ],
        const SizedBox(height: 14),
        Text('${context.t('foot.weekly_overview')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            Builder(builder: (ctx) {
              final meta = _statusMeta(ctx, (e['status'] ?? 'good').toString());
              return parityLogRow(
                ctx,
                title: '${fmtDateShort(ctx, (e['date'] ?? '').toString())} · ${ctx.t(meta[0] as String)}',
                subtitle: '${ctx.t(meta[1] as String)}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onTap: () {
                  setState(() => _date = (e['date'] ?? todayYmd()).toString());
                  _openForm(edit: e);
                },
                onEdit: () => _openForm(edit: e),
                onDelete: () => _delete(e),
              );
            }),
        parityTip(context, 'foot'),
      ],
    );
  }
}
