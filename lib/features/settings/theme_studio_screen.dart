import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../../theme/mh3nj_themes.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/omni_card.dart';

/// Theme Studio — 34 handcrafted mh3nj themes plus a live palette editor
/// and custom themes, matching the web/desktop ThemeStudio in v3.1.
class ThemeStudioScreen extends StatefulWidget {
  const ThemeStudioScreen({super.key});

  @override
  State<ThemeStudioScreen> createState() => _ThemeStudioScreenState();
}

class _ThemeStudioScreenState extends State<ThemeStudioScreen> {
  bool _initialized = false;
  late ThemeController _controller;
  late Mh3njTheme _editing;
  String _filter = 'all';
  final _searchController = TextEditingController();
  String? _toast;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _controller = context.read<ThemeController>();
    _editing = _controller.activeTheme ??
        kMh3njThemes.firstWhere((t) => t.id == 'firouzeh-dark', orElse: () => kMh3njThemes.first);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showToast(String msg) {
    setState(() => _toast = msg);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _selectPreset(Mh3njTheme thm) {
    setState(() => _editing = thm);
    _controller.setTheme(thm);
    _showToast(thm.name);
  }

  void _applyEditing() {
    _controller.setTheme(_editing);
    _showToast('${context.t('theme_studio.apply')}: ${_editing.name}');
  }

  Future<void> _saveCustom() async {
    await _controller.saveCustomTheme(_editing);
    if (!mounted) return;
    final stored = _controller.activeTheme;
    if (stored != null) {
      setState(() => _editing = stored);
    }
    _showToast('${context.t('theme_studio.save_custom')}: ${stored?.name ?? _editing.name}');
  }

  Future<void> _deleteCustom(String id) async {
    await _controller.deleteCustomTheme(id);
    if (!mounted) return;
    _showToast(context.t('common.delete'));
  }

  Future<void> _exportVsCode() async {
    final payload = {
      '\$schema': 'vscode://schemas/color-theme',
      'name': _editing.name,
      'type': _editing.isDark ? 'dark' : 'light',
      'colors': {
        'editor.background': Mh3njTheme.toHex(_editing.bgPrimary),
        'activityBar.background': Mh3njTheme.toHex(_editing.surface),
        'sideBar.background': Mh3njTheme.toHex(_editing.surface),
        'list.hoverBackground': Mh3njTheme.toHex(_editing.surfaceHover),
        'activityBarBadge.background': Mh3njTheme.toHex(_editing.accent),
        'button.background': Mh3njTheme.toHex(_editing.accent),
        'button.foreground': '#ffffff',
        'foreground': Mh3njTheme.toHex(_editing.textPrimary),
        'descriptionForeground': Mh3njTheme.toHex(_editing.textMuted),
        'panel.border': Mh3njTheme.toHex(_editing.border),
        'activityBar.border': Mh3njTheme.toHex(_editing.border),
      },
    };
    await Clipboard.setData(ClipboardData(text: const JsonEncoder.withIndent('  ').convert(payload)));
    if (mounted) _showToast('${context.t('theme_studio.export_vscode')}: ${_editing.name}');
  }

  Future<void> _importJson() async {
    try {
      final data = await Clipboard.getData('text/plain');
      final raw = data?.text;
      if (raw == null || raw.trim().isEmpty) {
        if (mounted) _showToast(context.t('theme_studio.invalid_json'));
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        if (mounted) _showToast(context.t('theme_studio.invalid_json'));
        return;
      }
      final map = Map<String, dynamic>.from(decoded);
      final colors = map['colors'] is Map ? Map<String, dynamic>.from(map['colors'] as Map) : <String, dynamic>{};
      final isDark = map['type'] == 'dark' ||
          (map['name']?.toString().toLowerCase().contains('dark') ?? false);
      final imported = Mh3njTheme(
        id: 'imported-${DateTime.now().millisecondsSinceEpoch}',
        name: map['name']?.toString() ?? 'Imported Theme',
        isDark: isDark,
        bgPrimary: Mh3njTheme.parseHex(
          (colors['editor.background'] ?? map['bgPrimary'] ?? (isDark ? '#1a1b26' : '#fcfcfd')).toString(),
        ),
        surface: Mh3njTheme.parseHex(
          (colors['activityBar.background'] ?? colors['sideBar.background'] ?? map['surface'] ?? (isDark ? '#24283b' : '#f0f0f2')).toString(),
        ),
        surfaceHover: Mh3njTheme.parseHex(
          (colors['list.hoverBackground'] ?? map['surfaceHover'] ?? (isDark ? '#2e334a' : '#e8e8ea')).toString(),
        ),
        accent: Mh3njTheme.parseHex(
          (colors['activityBarBadge.background'] ?? colors['button.background'] ?? map['accent'] ?? '#33b78d').toString(),
        ),
        textPrimary: Mh3njTheme.parseHex(
          (colors['foreground'] ?? map['textPrimary'] ?? (isDark ? '#c0caf5' : '#131315')).toString(),
        ),
        textMuted: Mh3njTheme.parseHex(
          (colors['descriptionForeground'] ?? map['textMuted'] ?? (isDark ? '#7a88cf' : '#68686f')).toString(),
        ),
        border: Mh3njTheme.parseHex(
          (colors['panel.border'] ?? colors['activityBar.border'] ?? map['border'] ?? (isDark ? '#2c2e40' : '#d8d8db')).toString(),
        ),
        custom: true,
      );
      await _controller.saveCustomTheme(imported);
      if (!mounted) return;
      setState(() => _editing = _controller.activeTheme ?? imported);
      _showToast('${context.t('theme_studio.import_json')}: ${imported.name}');
    } catch (_) {
      if (mounted) _showToast(context.t('theme_studio.invalid_json'));
    }
  }

  Future<Color?> _pickColor(String title, Color current) async {
    final textController = TextEditingController(text: Mh3njTheme.toHex(current));
    var selected = current;
    const swatches = [
      '#1f9d78', '#167a5c', '#2fb086', '#ef9180', '#c03820', '#ef8093', '#c0203b',
      '#8bbde4', '#2f79b1', '#7dca8c', '#2c773b', '#d38a73', '#994329', '#ecbe83',
      '#bc7a24', '#c28bd0', '#813993', '#86d4e9', '#2899b8', '#91a3d4', '#375095',
      '#f2e8e9', '#e8f2f2', '#f1f1f3', '#131315', '#284141', '#243b3b', '#050506',
      '#ffffff', '#111113', '#43262b', '#2e343b', '#372c27', '#32233c',
    ];
    final result = await showDialog<Color>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        return StatefulBuilder(builder: (ctx, setLocal) {
          return AlertDialog(
            title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final hex in swatches)
                        GestureDetector(
                          onTap: () {
                            final color = Mh3njTheme.parseHex(hex);
                            setLocal(() {
                              selected = color;
                              textController.text = hex;
                            });
                          },
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Mh3njTheme.parseHex(hex),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Mh3njTheme.toHex(selected) == hex ? c.brand : c.borderMedium,
                                width: Mh3njTheme.toHex(selected) == hex ? 2.5 : 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: textController,
                    decoration: InputDecoration(labelText: context.t('theme_studio.hex'), isDense: true),
                    onChanged: (v) {
                      final parsed = Mh3njTheme.parseHex(v, fallback: selected);
                      setLocal(() => selected = parsed);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(ctx.t('common.cancel'))),
              ElevatedButton(onPressed: () => Navigator.of(ctx).pop(selected), child: Text(ctx.t('common.save'))),
            ],
          );
        });
      },
    );
    textController.dispose();
    return result;
  }

  Future<void> _editColor(String label, Color current, Mh3njTheme Function(Color) update) async {
    final picked = await _pickColor(label, current);
    if (picked == null) return;
    setState(() => _editing = update(picked));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final controller = context.watch<ThemeController>();
    final themes = controller.allThemes;
    final query = _searchController.text.trim().toLowerCase();
    final filtered = themes.where((t) {
      if (_filter == 'dark' && !t.isDark) return false;
      if (_filter == 'light' && t.isDark) return false;
      if (query.isNotEmpty && !t.name.toLowerCase().contains(query)) return false;
      return true;
    }).toList();
    final active = controller.activeTheme;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('theme_studio.title'))),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header / offline storage banner
              OmniCard(
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.palette_outlined, color: c.brand, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t('theme_studio.real_offline').toUpperCase(),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.brand),
                          ),
                          const SizedBox(height: 3),
                          Text(context.t('theme_studio.subtitle'), style: TextStyle(fontSize: 12, color: c.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Palette editor
              OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${context.t('theme_studio.active_palette')}: ${_editing.name}',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            (_editing.isDark ? context.t('theme_studio.dark') : context.t('theme_studio.light')).toUpperCase(),
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.brand),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _colorField(context, context.t('theme_studio.background'), _editing.bgPrimary,
                        (color) => _editing.copyWith(bgPrimary: color)),
                    const SizedBox(height: 10),
                    _colorField(context, context.t('theme_studio.surface'), _editing.surface,
                        (color) => _editing.copyWith(surface: color)),
                    const SizedBox(height: 10),
                    _colorField(context, context.t('theme_studio.accent'), _editing.accent,
                        (color) => _editing.copyWith(accent: color)),
                    const SizedBox(height: 10),
                    _colorField(context, context.t('theme_studio.text'), _editing.textPrimary,
                        (color) => _editing.copyWith(textPrimary: color)),
                    const SizedBox(height: 10),
                    _colorField(context, context.t('theme_studio.border'), _editing.border,
                        (color) => _editing.copyWith(border: color)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _applyEditing,
                            icon: const Icon(Icons.check, size: 16),
                            label: Text(context.t('theme_studio.apply')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _saveCustom,
                            icon: const Icon(Icons.save_outlined, size: 16),
                            label: Text(context.t('theme_studio.save_custom')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _exportVsCode,
                            icon: const Icon(Icons.download_outlined, size: 15),
                            label: Text(context.t('theme_studio.export_vscode'), style: const TextStyle(fontSize: 11.5)),
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _importJson,
                            icon: const Icon(Icons.upload_outlined, size: 15),
                            label: Text(context.t('theme_studio.import_json'), style: const TextStyle(fontSize: 11.5)),
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Live preview
              _LivePreview(theme: _editing),
              const SizedBox(height: 22),

              // Presets gallery
              Text(
                context.t('theme_studio.presets_gallery'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(context.t('theme_studio.presets_desc'), style: TextStyle(fontSize: 12, color: c.textMuted)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _filterChip(context, 'all', '${context.t('theme_studio.all')} (${themes.length})'),
                  _filterChip(context, 'dark', context.t('theme_studio.dark')),
                  _filterChip(context, 'light', context.t('theme_studio.light')),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: context.t('theme_studio.search_placeholder'),
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, constraints) {
                final cols = constraints.maxWidth > 680 ? 3 : 2;
                final width = (constraints.maxWidth - (cols - 1) * 10) / cols;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final thm in filtered)
                      SizedBox(
                        width: width,
                        child: _ThemeCard(
                          theme: thm,
                          isActive: active?.id == thm.id,
                          isEditing: _editing.id == thm.id,
                          onTap: () => _selectPreset(thm),
                          onDelete: thm.custom ? () => _deleteCustom(thm.id) : null,
                        ),
                      ),
                  ],
                );
              }),
              const SizedBox(height: 18),
              OmniCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('theme_studio.active_theme'),
                              style: TextStyle(fontSize: 11, color: c.textMuted)),
                          const SizedBox(height: 2),
                          Text(active?.name ?? context.t('theme_studio.classic'),
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(context.t('theme_studio.done')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
          if (_toast != null)
            Positioned(
              left: 24,
              right: 24,
              bottom: 24,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.isDark ? c.surface : const Color(0xFF17171A),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.borderMedium),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_outline, size: 15, color: c.brand),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _toast!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.isDark ? c.textPrimary : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _colorField(BuildContext context, String label, Color color, Mh3njTheme Function(Color) update) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _editColor(label, color, update),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: c.borderMedium),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, color: c.textSecondary))),
            Text(
              Mh3njTheme.toHex(color).toUpperCase(),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.textMuted, fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(BuildContext context, String value, String label) {
    final c = context.colors;
    final active = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? c.brand : c.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: active ? c.brand : c.border),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: active ? c.brandInk : c.textSecondary),
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final Mh3njTheme theme;
  final bool isActive;
  final bool isEditing;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _ThemeCard({
    required this.theme,
    required this.isActive,
    required this.isEditing,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final badgeColor = theme.accent.withValues(alpha: 0.22);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isActive ? c.surfaceHover : c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActive
                  ? c.brand
                  : isEditing
                      ? c.brand.withValues(alpha: 0.6)
                      : c.border,
              width: isActive ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      theme.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                    ),
                  ),
                  if (onDelete != null)
                    GestureDetector(
                      onTap: onDelete,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(Icons.delete_outline, size: 15, color: c.statusBad),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(5)),
                    child: Text(
                      theme.isDark ? 'DARK' : 'LIGHT',
                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: theme.accent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: theme.bgPrimary,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.black.withValues(alpha: 0.12)),
                ),
                child: Row(
                  children: [
                    _swatch(theme.surface),
                    const SizedBox(width: 5),
                    _swatch(theme.accent),
                    const SizedBox(width: 5),
                    _swatch(theme.textPrimary),
                    const SizedBox(width: 5),
                    _swatch(theme.border),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        Mh3njTheme.toHex(theme.accent),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: theme.textMuted, fontFamily: 'monospace'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _swatch(Color color) => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _LivePreview extends StatelessWidget {
  final Mh3njTheme theme;
  const _LivePreview({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.bgPrimary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: theme.accent, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(context.t('theme_studio.preview'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: theme.textPrimary)),
              const Spacer(),
              Text(theme.name, style: TextStyle(fontSize: 10, color: theme.textMuted)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(context.t('dashboard.health_score'),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.textPrimary)),
                    ),
                    Text('98% ${context.t('synergy.optimal')}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: theme.accent)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: 0.92,
                    minHeight: 6,
                    backgroundColor: theme.border.withValues(alpha: 0.5),
                    valueColor: AlwaysStoppedAnimation(theme.accent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _previewStat(context.t('dashboard.glucose'), '94 mg/dL'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _previewStat(context.t('dashboard.blood_pressure'), '120/78'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _previewStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: theme.surface, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: theme.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: theme.textPrimary)),
        ],
      ),
    );
  }
}
