import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/agent/omni_mcp.dart';
import '../../core/agent/omni_tools.dart';
import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'ai_utils.dart';
import 'omni_cli_screen.dart';

/// Settings for AI tool calling, the in-app CLI console, and the MCP server.
class AiToolsScreen extends StatefulWidget {
  const AiToolsScreen({super.key});

  @override
  State<AiToolsScreen> createState() => _AiToolsScreenState();
}

class _AiToolsScreenState extends State<AiToolsScreen> {
  final _port = TextEditingController(text: '8765');
  final _token = TextEditingController();
  bool _allowLan = false;
  bool _autoStart = false;
  bool _enableTools = true;
  bool _fullAccess = false;
  bool _running = false;
  bool _busy = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final settings = await loadSettings();
    final port = LocalStore.instance.getString('omni_ai_mcp_port') ?? '8765';
    final token = LocalStore.instance.getString('omni_ai_mcp_token') ?? '';
    final lan = LocalStore.instance.getBool('omni_ai_mcp_lan') ?? false;
    final auto = LocalStore.instance.getBool('omni_ai_mcp_autostart') ?? false;
    if (!mounted) return;
    setState(() {
      _enableTools = settings.enableTools;
      _fullAccess = LocalStore.instance.getBool(kAiFullAccessKey) == true;
      _port.text = port;
      _token.text = token;
      _allowLan = lan;
      _autoStart = auto;
      _running = OmniMcpServer.instance.isRunning;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _port.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _toggleTools(bool value) async {
    setState(() => _enableTools = value);
    final settings = await loadSettings();
    settings.enableTools = value;
    await saveSettings(settings);
  }

  Future<void> _toggleFullAccess(bool value) async {
    setState(() => _fullAccess = value);
    await LocalStore.instance.setBool(kAiFullAccessKey, value);
  }

  Future<void> _savePrefs() async {
    await LocalStore.instance.setString('omni_ai_mcp_port', _port.text.trim());
    await LocalStore.instance.setString('omni_ai_mcp_token', _token.text.trim());
    await LocalStore.instance.setBool('omni_ai_mcp_lan', _allowLan);
    await LocalStore.instance.setBool('omni_ai_mcp_autostart', _autoStart);
  }

  Future<void> _start() async {
    final port = int.tryParse(_port.text.trim()) ?? 0;
    if (port < 1024 || port > 65535) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('ai.tools.bad_port'))));
      return;
    }
    setState(() => _busy = true);
    await _savePrefs();
    final ok = await OmniMcpServer.instance.start(port: port, token: _token.text.trim(), allowLan: _allowLan);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _running = ok;
    });
    if (!ok) {
      final err = OmniMcpServer.instance.lastError ?? '';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${context.t('ai.tools.start_failed')}: $err')));
    }
  }

  Future<void> _stop() async {
    setState(() => _busy = true);
    await OmniMcpServer.instance.stop();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _running = false;
    });
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('ai.tools.copied'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(backgroundColor: c.bgPrimary, body: const Center(child: CircularProgressIndicator()));
    }
    final server = OmniMcpServer.instance;
    final url = server.isRunning ? server.url : 'http://127.0.0.1:${_port.text.trim()}/mcp';
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('ai.tools.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome_outlined, size: 18, color: c.brand),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.t('ai.tools.capabilities'),
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(context.t('ai.tools.capabilities_desc', {'count': '${OmniToolRegistry.tools.length}'}), style: TextStyle(fontSize: 12, color: c.textSecondary)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tool in OmniToolRegistry.tools)
                      Chip(
                        label: Text(tool.name, style: const TextStyle(fontSize: 10.5)),
                        visualDensity: VisualDensity.compact,
                        backgroundColor: c.bgTertiary,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.t('ai.settings.tools'), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: c.textPrimary)),
                  subtitle: Text(context.t('ai.settings.tools_desc'), style: TextStyle(fontSize: 11, color: c.textMuted)),
                  value: _enableTools,
                  activeColor: c.brand,
                  onChanged: _toggleTools,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.t('ai.settings.full_access'), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: c.textPrimary)),
                  subtitle: Text(context.t('ai.settings.full_access_desc'), style: TextStyle(fontSize: 11, color: c.textMuted)),
                  value: _fullAccess,
                  activeColor: c.brand,
                  onChanged: _toggleFullAccess,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.t('ai.tools.cli_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                const SizedBox(height: 4),
                Text(context.t('ai.tools.cli_desc'), style: TextStyle(fontSize: 12, color: c.textSecondary)),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OmniCliScreen())),
                  icon: const Icon(Icons.terminal, size: 16),
                  label: Text(context.t('ai.tools.open_cli')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.hub_outlined, size: 18, color: c.brand),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(context.t('ai.tools.mcp_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _running ? c.statusGood.withValues(alpha: 0.15) : c.bgTertiary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _running ? context.t('ai.tools.running') : context.t('ai.tools.stopped'),
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _running ? c.statusGood : c.textMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(context.t('ai.tools.mcp_desc'), style: TextStyle(fontSize: 12, color: c.textSecondary)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _port,
                        keyboardType: TextInputType.number,
                        enabled: !_running,
                        decoration: InputDecoration(labelText: context.t('ai.tools.port'), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _token,
                        enabled: !_running,
                        decoration: InputDecoration(labelText: context.t('ai.tools.token'), helperText: context.t('ai.tools.token_hint'), isDense: true),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.t('ai.tools.lan'), style: TextStyle(fontSize: 12.5, color: c.textPrimary)),
                  subtitle: Text(context.t('ai.tools.lan_desc'), style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                  value: _allowLan,
                  activeColor: c.brand,
                  onChanged: _running ? null : (v) => setState(() => _allowLan = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.t('ai.tools.autostart'), style: TextStyle(fontSize: 12.5, color: c.textPrimary)),
                  value: _autoStart,
                  activeColor: c.brand,
                  onChanged: (v) async {
                    setState(() => _autoStart = v);
                    await _savePrefs();
                  },
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _busy || _running ? null : _start,
                        icon: const Icon(Icons.play_arrow, size: 16),
                        label: Text(context.t('ai.tools.start')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy || !_running ? null : _stop,
                        icon: const Icon(Icons.stop, size: 16),
                        label: Text(context.t('ai.tools.stop')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.t('ai.tools.mcp_url'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textMuted)),
                      const SizedBox(height: 4),
                      SelectableText(url, style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: c.textPrimary)),
                      const SizedBox(height: 8),
                      Text(context.t('ai.tools.health_url'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textMuted)),
                      const SizedBox(height: 4),
                      SelectableText(url.replaceAll('/mcp', '/health'), style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: c.textPrimary)),
                      const SizedBox(height: 8),
                      Text(context.t('ai.tools.client_hint'), style: TextStyle(fontSize: 11, color: c.textSecondary)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _copy(url),
                        icon: const Icon(Icons.copy_outlined, size: 15),
                        label: Text(context.t('ai.tools.copy_url')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(context.t('ai.tools.security_note'), style: TextStyle(fontSize: 11, color: c.textMuted)),
        ],
      ),
    );
  }
}
