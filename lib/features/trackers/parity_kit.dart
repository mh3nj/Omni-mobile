import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'photo_util.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

/// Shared helpers used by the parity trackers (web/desktop data model).
String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String todayYmd() => ymd(DateTime.now());

String _two(int v) => v.toString().padLeft(2, '0');
String hhmm(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

String fmtDateShort(BuildContext context, String date) {
  final d = DateTime.tryParse(date.trim());
  if (d == null) return date;
  return DateFormat('MMM d, y').format(d.isUtc ? d.toLocal() : d);
}

/// Normalizes the many timestamp shapes used by web, desktop, and old mobile
/// builds ("2026-08-20T21:25:58.406094", ISO UTC, or plain HH:mm).
String fmtEntryDate(BuildContext context, Map<String, dynamic> entry) {
  final ymdValue = OmniData.entryDate(entry);
  if (ymdValue.isEmpty) return '—';
  return fmtDateShort(context, ymdValue);
}

String fmtEntryTime(Map<String, dynamic> entry) {
  final t = OmniData.entryTime(entry);
  if (t != null) return hhmm(t);
  final raw = entry['time']?.toString() ?? '';
  return raw.isEmpty ? '—' : raw;
}

String fmtEntryDateTime(Map<String, dynamic> entry) {
  final t = OmniData.entryTime(entry);
  if (t == null) return '—';
  return DateFormat('yyyy-MM-dd HH:mm').format(t);
}

bool keyExists(BuildContext context, String key) => context.t(key) != key;

/// Reads a JSON list from LocalStore, skipping entries that do not parse.
List<Map<String, dynamic>> readList(String key) {
  final raw = LocalStore.instance.getList(key);
  return raw.map((e) => Map<String, dynamic>.from(e)).toList();
}

Future<void> writeList(String key, List<Map<String, dynamic>> items) =>
    LocalStore.instance.setList(key, items);

String newId() => DateTime.now().millisecondsSinceEpoch.toString();

Future<bool> confirmDelete(BuildContext context, String messageKey) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(context.t('common.delete')),
      content: Text(context.t(messageKey)),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.t('common.cancel'))),
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.t('common.delete'),
                style: const TextStyle(color: Colors.red))),
      ],
    ),
  );
  return res == true;
}

class FieldOption {
  final String value;
  final String labelKey;
  const FieldOption(this.value, this.labelKey);
}

List<FieldOption> prefixOptions(String prefix, List<String> values) =>
    [for (final v in values) FieldOption(v, '$prefix.$v')];

enum FieldKind {
  text,
  multiline,
  integer,
  decimal,
  toggle,
  choice,
  multiChoice,
  slider,
  date,
  time
}

class FieldDef {
  final String key;
  final FieldKind kind;
  final String labelKey;
  final String? hintKey;
  final List<FieldOption> options;
  final double min;
  final double max;
  final int divisions;
  final bool requiredField;
  final bool storeLabel;
  final bool visibleByDefault;
  final bool Function(Map<String, dynamic> values)? visibleWhen;

  const FieldDef(
    this.key,
    this.kind, {
    this.labelKey = '',
    this.hintKey,
    this.options = const [],
    this.min = 1,
    this.max = 5,
    this.divisions = 4,
    this.requiredField = false,
    this.storeLabel = false,
    this.visibleByDefault = true,
    this.visibleWhen,
  });
}

String fieldLabel(BuildContext context, FieldDef f) =>
    f.labelKey.isEmpty ? f.key : context.t(f.labelKey);

String optionLabel(BuildContext context, FieldOption o) =>
    o.labelKey.isEmpty ? o.value : context.t(o.labelKey);

/// Body of a parity entry form. Returns a map ready to merge into a record.
class ParityFormBody extends StatefulWidget {
  final List<FieldDef> fields;
  final Map<String, dynamic> initial;
  final VoidCallback onChanged;
  final GlobalKey<FormState>? formKey;
  final void Function(Map<String, dynamic> values) onValues;

  const ParityFormBody({
    super.key,
    required this.fields,
    required this.initial,
    required this.onChanged,
    this.formKey,
    required this.onValues,
  });

  @override
  State<ParityFormBody> createState() => _ParityFormBodyState();
}

class _ParityFormBodyState extends State<ParityFormBody> {
  final Map<String, dynamic> _values = {};
  final Map<String, TextEditingController> _ctrls = {};

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final v = widget.initial[f.key];
      switch (f.kind) {
        case FieldKind.text:
        case FieldKind.multiline:
          _ctrls[f.key] =
              TextEditingController(text: v == null ? '' : v.toString());
          _values[f.key] = v == null ? '' : v.toString();
          break;
        case FieldKind.integer:
        case FieldKind.decimal:
          _ctrls[f.key] =
              TextEditingController(text: v == null ? '' : v.toString());
          _values[f.key] = v;
          break;
        case FieldKind.toggle:
          _values[f.key] = v is bool ? v : false;
          break;
        case FieldKind.choice:
          _values[f.key] = v != null
              ? v.toString()
              : (f.options.isNotEmpty ? f.options.first.value : '');
          break;
        case FieldKind.date:
        case FieldKind.time:
          _values[f.key] =
              v ?? (f.options.isNotEmpty ? f.options.first.value : '');
          break;
        case FieldKind.multiChoice:
          _values[f.key] = v is List
              ? List<String>.from(v.map((e) => e.toString()))
              : <String>[];
          break;
        case FieldKind.slider:
          _values[f.key] = v is num ? v.round() : f.min.round();
          break;
      }
    }
    _emit();
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _read() {
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      switch (f.kind) {
        case FieldKind.text:
        case FieldKind.multiline:
          out[f.key] = _ctrls[f.key]!.text.trim();
          break;
        case FieldKind.integer:
          final t = _ctrls[f.key]!.text.trim();
          out[f.key] = t.isEmpty ? null : int.tryParse(t);
          break;
        case FieldKind.decimal:
          final t = _ctrls[f.key]!.text.trim();
          out[f.key] = t.isEmpty ? null : double.tryParse(t);
          break;
        case FieldKind.toggle:
        case FieldKind.choice:
        case FieldKind.multiChoice:
        case FieldKind.slider:
        case FieldKind.date:
        case FieldKind.time:
          out[f.key] = _values[f.key];
          break;
      }
    }
    return out;
  }

  void _emit() => widget.onValues(_read());

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vals = _read();
    final children = <Widget>[];
    for (final f in widget.fields) {
      if (f.visibleWhen != null && !f.visibleWhen!(vals)) continue;
      final label = fieldLabel(context, f);
      switch (f.kind) {
        case FieldKind.toggle:
          children.add(SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label,
                style: TextStyle(fontSize: 13.5, color: c.textPrimary)),
            value: _values[f.key] == true,
            activeColor: c.brand,
            onChanged: (v) {
              setState(() => _values[f.key] = v);
              widget.onChanged();
              _emit();
            },
          ));
          break;
        case FieldKind.choice:
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label.isNotEmpty)
                  Text(label,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final o in f.options)
                      ChoiceChip(
                        label: Text(optionLabel(context, o)),
                        selected: _values[f.key] == o.value,
                        onSelected: (_) {
                          setState(() => _values[f.key] = o.value);
                          widget.onChanged();
                          _emit();
                        },
                        selectedColor: c.brand,
                        labelStyle: TextStyle(
                            color: _values[f.key] == o.value
                                ? c.brandInk
                                : c.textSecondary,
                            fontSize: 12),
                        backgroundColor: c.bgTertiary,
                      ),
                  ],
                ),
              ],
            ),
          ));
          break;
        case FieldKind.multiChoice:
          final sel = List<String>.from((_values[f.key] as List?) ?? const []);
          String sv(FieldOption o) =>
              f.storeLabel ? optionLabel(context, o) : o.value;
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label.isNotEmpty)
                  Text(label,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final o in f.options)
                      FilterChip(
                        label: Text(optionLabel(context, o)),
                        selected: sel.contains(sv(o)),
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              sel.add(sv(o));
                            } else {
                              sel.remove(sv(o));
                            }
                            _values[f.key] = List<String>.from(sel);
                          });
                          widget.onChanged();
                          _emit();
                        },
                        selectedColor: c.statusWarn.withValues(alpha: 0.25),
                        labelStyle:
                            TextStyle(fontSize: 11.5, color: c.textSecondary),
                        backgroundColor: c.bgTertiary,
                      ),
                  ],
                ),
              ],
            ),
          ));
          break;
        case FieldKind.slider:
          final v = (_values[f.key] as num?)?.toDouble() ?? f.min;
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$label: ${v.round()}',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary)),
                Slider(
                  value: v.clamp(f.min, f.max),
                  min: f.min,
                  max: f.max,
                  divisions: f.divisions,
                  onChanged: (nv) {
                    setState(() => _values[f.key] = nv.round());
                    widget.onChanged();
                    _emit();
                  },
                ),
              ],
            ),
          ));
          break;
        case FieldKind.date:
        case FieldKind.time:
          final val = (_values[f.key] ?? '').toString();
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () async {
                if (f.kind == FieldKind.date) {
                  final cur = DateTime.tryParse(val) ?? DateTime.now();
                  final picked = await showDatePicker(
                      context: context,
                      initialDate: cur,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100));
                  if (picked != null) {
                    setState(() => _values[f.key] = ymd(picked));
                    widget.onChanged();
                    _emit();
                  }
                } else {
                  final parts = val.split(':');
                  final cur = TimeOfDay(
                      hour: int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 8,
                      minute:
                          int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0);
                  final picked =
                      await showTimePicker(context: context, initialTime: cur);
                  if (picked != null) {
                    setState(() => _values[f.key] =
                        '${_two(picked.hour)}:${_two(picked.minute)}');
                    widget.onChanged();
                    _emit();
                  }
                }
              },
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                    border: Border.all(color: c.borderMedium),
                    borderRadius: BorderRadius.circular(12)),
                child: Text('$label: $val',
                    style: TextStyle(fontSize: 13.5, color: c.textPrimary)),
              ),
            ),
          ));
          break;
        case FieldKind.text:
        case FieldKind.multiline:
        case FieldKind.integer:
        case FieldKind.decimal:
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: _ctrls[f.key],
              keyboardType: f.kind == FieldKind.integer
                  ? TextInputType.number
                  : (f.kind == FieldKind.decimal
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text),
              maxLines: f.kind == FieldKind.multiline ? 2 : 1,
              decoration: InputDecoration(
                  labelText: label,
                  hintText: f.hintKey == null ? null : context.t(f.hintKey!)),
              onChanged: (_) {
                widget.onChanged();
                _emit();
              },
            ),
          ));
          break;
      }
    }
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children);
  }
}

/// Opens a bottom sheet form and returns the collected values, or null.
Future<Map<String, dynamic>?> showParityForm(
  BuildContext context, {
  required String titleKey,
  required List<FieldDef> fields,
  Map<String, dynamic> initial = const {},
  String? saveKey,
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ParityFormSheet(
      titleKey: titleKey,
      fields: fields,
      initial: initial,
      saveKey: saveKey,
    ),
  );
}

/// Keeps the Form key and collected values stable across keyboard-driven
/// rebuilds. Creating a new GlobalKey inside the sheet builder made Android
/// rebuild the text fields when the IME opened, which instantly closed it.
class _ParityFormSheet extends StatefulWidget {
  final String titleKey;
  final List<FieldDef> fields;
  final Map<String, dynamic> initial;
  final String? saveKey;

  const _ParityFormSheet({
    required this.titleKey,
    required this.fields,
    required this.initial,
    this.saveKey,
  });

  @override
  State<_ParityFormSheet> createState() => _ParityFormSheetState();
}

class _ParityFormSheetState extends State<_ParityFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  Map<String, dynamic> _values = {};

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                    child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                            color: c.border,
                            borderRadius: BorderRadius.circular(4)))),
                const SizedBox(height: 16),
                Text(context.t(widget.titleKey),
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary)),
                const SizedBox(height: 14),
                Form(
                  key: _formKey,
                  child: ParityFormBody(
                    fields: widget.fields,
                    initial: widget.initial,
                    formKey: _formKey,
                    onChanged: () {},
                    onValues: (v) => _values = v,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      for (final f in widget.fields) {
                        if (f.requiredField &&
                            (_values[f.key] == null || _values[f.key] == '')) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content:
                                  Text('${fieldLabel(context, f)} required')));
                          return;
                        }
                      }
                      Navigator.of(context).pop(_values);
                    },
                    child: Text(context.t(widget.saveKey ?? 'common.save')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget parityHeader(BuildContext context,
    {required String titleKey,
    required IconData icon,
    Widget? trailing,
    String? subtitle}) {
  final c = context.colors;
  return Row(
    children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: c.brand, size: 19),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t(titleKey),
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary)),
            if (subtitle != null)
              Text(subtitle,
                  style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
          ],
        ),
      ),
      if (trailing != null) trailing,
    ],
  );
}

Widget parityStat(BuildContext context,
    {required String label,
    required String value,
    Color? valueColor,
    String? valueKey}) {
  final c = context.colors;
  return OmniCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: c.textTertiary)),
        const SizedBox(height: 6),
        Text(
            valueKey == null
                ? value
                : context.t(
                    valueKey, {'value': value, 'days': value, 'count': value}),
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: valueColor ?? c.textPrimary)),
      ],
    ),
  );
}

Widget parityTip(BuildContext context, String prefix) {
  final titleKey = '$prefix.tip_title';
  final textKey = '$prefix.tip_text';
  if (!keyExists(context, titleKey) || !keyExists(context, textKey))
    return const SizedBox.shrink();
  final c = context.colors;
  return Padding(
    padding: const EdgeInsets.only(top: 16),
    child: OmniCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline, size: 18, color: c.brand),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t(titleKey),
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: c.textPrimary)),
                const SizedBox(height: 4),
                Text(context.t(textKey),
                    style: TextStyle(
                        fontSize: 12, color: c.textSecondary, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget parityLogRow(
  BuildContext context, {
  required String title,
  String? subtitle,
  String? trailing,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
  VoidCallback? onTap,
}) {
  final c = context.colors;
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: OmniCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: c.textPrimary)),
                if (subtitle != null && subtitle.isNotEmpty)
                  Text(subtitle,
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
              ],
            ),
          ),
          if (trailing != null)
            Text(trailing,
                style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
          if (onEdit != null)
            IconButton(
                icon: Icon(Icons.edit_outlined, size: 16, color: c.textMuted),
                onPressed: onEdit),
          if (onDelete != null)
            IconButton(
                icon: Icon(Icons.close, size: 16, color: c.textMuted),
                onPressed: onDelete),
        ],
      ),
    ),
  );
}

Map<String, dynamic> parseJsonObj(dynamic v) {
  if (v is Map) return Map<String, dynamic>.from(v);
  if (v is String && v.isNotEmpty) {
    try {
      final d = jsonDecode(v);
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
  }
  return {};
}

class OmniStatBox extends StatelessWidget {
  final String title;
  final List<String> lines;
  final bool highlight;
  const OmniStatBox(
      {super.key,
      required this.title,
      required this.lines,
      this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: highlight ? c.brand : c.border, width: highlight ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: highlight ? c.brand : c.textPrimary)),
          const SizedBox(height: 4),
          for (final l in lines)
            Text(l, style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
        ],
      ),
    );
  }
}

class OmniInfoCard extends StatelessWidget {
  final String titleKey;
  final String textKey;
  const OmniInfoCard(
      {super.key, required this.titleKey, required this.textKey});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: OmniCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t(titleKey),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: c.textPrimary)),
            const SizedBox(height: 6),
            Text(context.t(textKey),
                style: TextStyle(
                    fontSize: 12.5, color: c.textSecondary, height: 1.4)),
          ],
        ),
      ),
    );
  }
}

class OmniEntryTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? photo;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const OmniEntryTile(
      {super.key,
      required this.title,
      required this.subtitle,
      this.photo,
      this.onEdit,
      this.onDelete});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final provider = photoProvider(photo);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OmniCard(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (provider != null)
              Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image(
                          image: provider,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: c.textPrimary)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle,
                        style:
                            TextStyle(fontSize: 11.5, color: c.textTertiary)),
                ],
              ),
            ),
            if (onEdit != null)
              IconButton(
                  icon: Icon(Icons.edit_outlined, size: 16, color: c.textMuted),
                  onPressed: onEdit),
            if (onDelete != null)
              IconButton(
                  icon: Icon(Icons.close, size: 16, color: c.textMuted),
                  onPressed: onDelete),
          ],
        ),
      ),
    );
  }
}
