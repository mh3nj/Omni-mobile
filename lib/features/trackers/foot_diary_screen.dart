import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_foot_diary';

enum _FootStatus { good, warning, critical }

class _FootCheck {
  final String id;
  final _FootStatus leftStatus;
  final _FootStatus rightStatus;
  final String notes;
  final DateTime time;

  _FootCheck({required this.id, required this.leftStatus, required this.rightStatus, this.notes = '', required this.time});

  Map<String, dynamic> toJson() => {
        'id': id,
        'leftStatus': leftStatus.name,
        'rightStatus': rightStatus.name,
        'notes': notes,
        'time': time.toIso8601String(),
      };

  factory _FootCheck.fromJson(Map<String, dynamic> j) => _FootCheck(
        id: j['id'] as String,
        leftStatus: _FootStatus.values.byName(j['leftStatus'] as String),
        rightStatus: _FootStatus.values.byName(j['rightStatus'] as String),
        notes: (j['notes'] as String?) ?? '',
        time: DateTime.parse(j['time'] as String),
      );
}

class FootDiaryScreen extends StatefulWidget {
  const FootDiaryScreen({super.key});

  @override
  State<FootDiaryScreen> createState() => _FootDiaryScreenState();
}

class _FootDiaryScreenState extends State<FootDiaryScreen> {
  List<_FootCheck> _checks = [];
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
      _checks = raw.map(_FootCheck.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _checks.map((c) => c.toJson()).toList());

  Future<void> _add(_FootStatus left, _FootStatus right, String notes) async {
    setState(() {
      _checks.insert(0, _FootCheck(id: DateTime.now().microsecondsSinceEpoch.toString(), leftStatus: left, rightStatus: right, notes: notes, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _checks.removeWhere((c) => c.id == id));
    await _persist();
  }

  Color _statusColor(_FootStatus s, OmniColors c) {
    switch (s) {
      case _FootStatus.good:
        return c.statusGood;
      case _FootStatus.warning:
        return c.statusWarn;
      case _FootStatus.critical:
        return c.statusBad;
    }
  }

  String _statusLabel(_FootStatus s, BuildContext context) {
    switch (s) {
      case _FootStatus.good:
        return context.t('foot.status_good');
      case _FootStatus.warning:
        return context.t('foot.status_warning');
      case _FootStatus.critical:
        return context.t('foot.status_critical');
    }
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddFootCheckSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('foot.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('foot.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('foot.today_check'))),
            ),
            const SizedBox(height: 22),
            Text(context.t('foot.weekly_overview'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (_checks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
              )
            else
              for (final chk in _checks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              _FootPill(label: context.t('foot.left_foot'), color: _statusColor(chk.leftStatus, c), status: _statusLabel(chk.leftStatus, context)),
                              const SizedBox(width: 8),
                              _FootPill(label: context.t('foot.right_foot'), color: _statusColor(chk.rightStatus, c), status: _statusLabel(chk.rightStatus, context)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(chk.id)),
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

class _FootPill extends StatelessWidget {
  final String label;
  final Color color;
  final String status;
  const _FootPill({required this.label, required this.color, required this.status});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10.5, color: c.textTertiary)),
          Row(
            children: [
              Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Flexible(child: Text(status, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary), overflow: TextOverflow.ellipsis)),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddFootCheckSheet extends StatefulWidget {
  final Future<void> Function(_FootStatus left, _FootStatus right, String notes) onSubmit;
  const _AddFootCheckSheet({required this.onSubmit});

  @override
  State<_AddFootCheckSheet> createState() => _AddFootCheckSheetState();
}

class _AddFootCheckSheetState extends State<_AddFootCheckSheet> {
  _FootStatus _left = _FootStatus.good;
  _FootStatus _right = _FootStatus.good;
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Widget _statusPicker(String label, _FootStatus value, ValueChanged<_FootStatus> onChanged, OmniColors c, BuildContext context) {
    Color colorOf(_FootStatus s) {
      switch (s) {
        case _FootStatus.good:
          return c.statusGood;
        case _FootStatus.warning:
          return c.statusWarn;
        case _FootStatus.critical:
          return c.statusBad;
      }
    }

    String labelOf(_FootStatus s) {
      switch (s) {
        case _FootStatus.good:
          return context.t('foot.status_good');
        case _FootStatus.warning:
          return context.t('foot.status_warning');
        case _FootStatus.critical:
          return context.t('foot.status_critical');
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final s in _FootStatus.values)
              ChoiceChip(
                label: Text(labelOf(s)),
                selected: value == s,
                onSelected: (_) => onChanged(s),
                selectedColor: colorOf(s),
                labelStyle: TextStyle(color: value == s ? Colors.white : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12),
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
              Text(context.t('foot.today_check'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              _statusPicker(context.t('foot.left_foot'), _left, (v) => setState(() => _left = v), c, context),
              const SizedBox(height: 14),
              _statusPicker(context.t('foot.right_foot'), _right, (v) => setState(() => _right = v), c, context),
              const SizedBox(height: 14),
              TextField(controller: _notesController, maxLines: 2, decoration: InputDecoration(labelText: context.t('foot.notes_placeholder'))),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    await widget.onSubmit(_left, _right, _notesController.text.trim());
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(context.t('foot.save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
