import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/omni_card.dart';
import 'theme_studio_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  Future<void> _loadName() async {
    await LocalStore.instance.init();
    final name = LocalStore.instance.getString('omni_user_name') ?? '';
    if (mounted) {
      setState(() {
        _nameController.text = name;
      });
    }
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    await LocalStore.instance.setString('omni_user_name', name);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('settings.user_name_saved'))),
      );
    }
  }

  Future<void> _clearData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.t('settings.clear_all_data')),
        content: Text(context.t('settings.clear_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.t('common.cancel'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.t('settings.clear_all_data'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await LocalStore.instance.init();
    await LocalStore.instance.clearAll();
    if (mounted) {
      setState(() {
        _nameController.text = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('settings.clear_success'))),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final locale = context.watch<LocaleController>();
    final theme = context.watch<ThemeController>();

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('settings.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(context.t('settings.user_name'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: context.t('settings.user_name'),
                    hintText: context.t('settings.user_name_placeholder'),
                    helperText: context.t('settings.user_name_note'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _saveName,
                    child: Text(context.t('common.save')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('settings.theme'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.palette_outlined, size: 20, color: c.brand),
                  title: Text(context.t('theme_studio.title'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary)),
                  subtitle: Text(
                    theme.activeTheme?.name ?? context.t('theme_studio.presets_desc'),
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                  ),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThemeStudioScreen())),
                ),
                Divider(height: 1, color: c.border),
                _RadioRow(
                  label: context.t('settings.light'),
                  icon: Icons.light_mode_outlined,
                  selected: theme.activeTheme == null && theme.mode == ThemeMode.light,
                  onTap: () => context.read<ThemeController>().setMode(ThemeMode.light),
                ),
                Divider(height: 1, color: c.border),
                _RadioRow(
                  label: context.t('settings.dark'),
                  icon: Icons.dark_mode_outlined,
                  selected: theme.activeTheme == null && theme.mode == ThemeMode.dark,
                  onTap: () => context.read<ThemeController>().setMode(ThemeMode.dark),
                ),
                Divider(height: 1, color: c.border),
                _RadioRow(
                  label: 'System',
                  icon: Icons.settings_suggest_outlined,
                  selected: theme.activeTheme == null && theme.mode == ThemeMode.system,
                  onTap: () => context.read<ThemeController>().setMode(ThemeMode.system),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('settings.language'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < kSupportedLocales.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: c.border),
                  _RadioRow(
                    label: kLanguageNativeNames[kSupportedLocales[i].languageCode]!,
                    icon: Icons.language,
                    selected: locale.locale.languageCode == kSupportedLocales[i].languageCode,
                    onTap: () => context.read<LocaleController>().setLocale(kSupportedLocales[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 26),
          OmniCard(
            child: Row(
              children: [
                Text(context.t('app.name'), style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary)),
                const Spacer(),
                Text('Version 3.1.0', style: TextStyle(color: c.textTertiary, fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('settings.danger_zone'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.red.shade400)),
          const SizedBox(height: 10),
          OmniCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: Colors.red.shade400),
              title: Text(context.t('settings.clear_all_data'), style: TextStyle(color: Colors.red.shade400, fontSize: 13.5)),
              trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
              onTap: _clearData,
            ),
          ),
        ],
      ),
    );
  }
}

class _RadioRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _RadioRow({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.textSecondary),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(fontSize: 14, color: c.textPrimary, fontWeight: FontWeight.w500))),
            if (selected) Icon(Icons.check_circle, size: 19, color: c.brand) else Icon(Icons.circle_outlined, size: 19, color: c.borderMedium),
          ],
        ),
      ),
    );
  }
}
