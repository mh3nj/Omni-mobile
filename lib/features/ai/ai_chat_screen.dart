import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/agent/omni_tools.dart';
import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../ai/ai_utils.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  List<AiConversation> _chats = [];
  AiConversation? _active;
  AiSettings _settings = defaultAiSettings();
  bool _loaded = false;
  bool _showSidebar = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final chats = await loadChats();
    final settings = await loadSettings();
    setState(() {
      _chats = chats;
      _settings = settings;
      _loaded = true;
    });
    if (chats.isEmpty) {
      _newChat();
    } else {
      _active = chats.first;
    }
  }

  Future<void> _persist() async {
    await saveChats(_chats);
  }

  Future<void> _newChat() async {
    final conv = createConversation(_settings.defaultProvider, context.t('ai.new_chat'));
    setState(() {
      _chats.insert(0, conv);
      _active = conv;
    });
    await _persist();
  }

  Future<void> _updateActive(AiConversation conv) async {
    setState(() {
      final idx = _chats.indexWhere((c) => c.id == conv.id);
      if (idx != -1) {
        _chats[idx] = conv;
        _active = conv;
      }
    });
    await _persist();
  }

  Future<void> _deleteChat(AiConversation conv) async {
    setState(() {
      _chats.removeWhere((c) => c.id == conv.id);
      if (_active?.id == conv.id) {
        _active = _chats.isEmpty ? null : _chats.first;
      }
    });
    await _persist();
  }

  Future<void> _openSettings() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AiSettingsScreen(settings: _settings)),
    );
    if (result is AiSettings) {
      setState(() => _settings = result);
      await saveSettings(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(backgroundColor: c.bgPrimary, body: const Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(
        title: Text(context.t('ai.title')),
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => setState(() => _showSidebar = !_showSidebar),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.settings_outlined), onPressed: _openSettings),
        ],
      ),
      body: Row(
        children: [
          if (_showSidebar && _chats.isNotEmpty)
            SizedBox(
              width: 230,
              child: _Sidebar(
                chats: _chats,
                activeId: _active?.id,
                onSelect: (conv) => setState(() => _active = conv),
                onNew: _newChat,
                onDelete: _deleteChat,
              ),
            ),
          Expanded(
            child: _active == null
                ? Center(child: Text(context.t('ai.no_conversations'), style: TextStyle(color: c.textMuted)))
                : _ChatWindow(
                    conversation: _active!,
                    settings: _settings,
                    onUpdate: _updateActive,
                  ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final List<AiConversation> chats;
  final String? activeId;
  final ValueChanged<AiConversation> onSelect;
  final VoidCallback onNew;
  final ValueChanged<AiConversation> onDelete;
  const _Sidebar({required this.chats, required this.activeId, required this.onSelect, required this.onNew, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(color: c.surface, border: Border(right: BorderSide(color: c.bgTertiary, width: 1))),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onNew,
                icon: const Icon(Icons.add, size: 16),
                label: Text(context.t('ai.new_chat')),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: chats.length,
              itemBuilder: (context, i) {
                final chat = chats[i];
                final selected = chat.id == activeId;
                return InkWell(
                  onTap: () => onSelect(chat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    color: selected ? c.bgTertiary : Colors.transparent,
                    child: Row(
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 15, color: selected ? c.brand : c.textMuted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            chat.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: selected ? c.textPrimary : c.textSecondary, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.close, size: 14, color: c.textMuted),
                          onPressed: () => onDelete(chat),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatWindow extends StatefulWidget {
  final AiConversation conversation;
  final AiSettings settings;
  final ValueChanged<AiConversation> onUpdate;
  const _ChatWindow({required this.conversation, required this.settings, required this.onUpdate});

  @override
  State<_ChatWindow> createState() => _ChatWindowState();
}

class _ChatWindowState extends State<_ChatWindow> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _isLoading = false;
  String _streamingText = '';
  bool _cancelled = false;

  static const _maxInputLength = 4000;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty || _isLoading) return;
    if (trimmed.length > _maxInputLength) return;

    final userMessage = AiMessage(role: 'user', content: trimmed, timestamp: DateTime.now());
    final updatedMessages = [...widget.conversation.messages, userMessage];
    _controller.clear();
    setState(() {
      _isLoading = true;
      _streamingText = '';
      _cancelled = false;
    });

    if (updatedMessages.length == 1) {
      final updated = AiConversation(
        id: widget.conversation.id,
        title: updateTitle(updatedMessages),
        messages: updatedMessages,
        provider: widget.conversation.provider,
        model: widget.conversation.model,
        createdAt: widget.conversation.createdAt,
        updatedAt: DateTime.now(),
      );
      widget.onUpdate(updated);
    }

    final messagesWithSystem = updatedMessages.any((m) => m.role == 'system')
        ? updatedMessages
        : [AiMessage(role: 'system', content: kHealthSystemPrompt, timestamp: DateTime.now()), ...updatedMessages];

    final convToSend = AiConversation(
      id: widget.conversation.id,
      title: widget.conversation.title,
      messages: messagesWithSystem,
      provider: widget.conversation.provider,
      model: widget.conversation.model,
      createdAt: widget.conversation.createdAt,
      updatedAt: DateTime.now(),
    );

    final stream = StreamController<String>();
    final sub = stream.stream.listen((chunk) {
      setState(() => _streamingText += chunk);
      _scrollToBottom();
    });

    try {
      final fullResponse = await sendMessage(convToSend, widget.settings, stream: stream, cancel: _cancelled);
      final assistantMessage = AiMessage(role: 'assistant', content: fullResponse, timestamp: DateTime.now());
      final finalMessages = [...updatedMessages, assistantMessage];
      setState(() => _streamingText = '');
      final updated = AiConversation(
        id: widget.conversation.id,
        title: updateTitle(finalMessages),
        messages: finalMessages,
        provider: widget.conversation.provider,
        model: widget.conversation.model,
        createdAt: widget.conversation.createdAt,
        updatedAt: DateTime.now(),
      );
      widget.onUpdate(updated);
    } catch (e) {
      setState(() => _streamingText = '');
      if (!_cancelled) {
        String key = 'ai.errors.unknown';
        if (e is AiApiError) {
          if (e.isNoKey) key = 'ai.errors.no_key';
          else if (e.isTimeout) key = 'ai.errors.timeout';
          else if (e.isNetwork) key = 'ai.errors.network';
          else key = 'ai.errors.unknown';
        }
        final errorMessage = AiMessage(role: 'assistant', content: '⚠️ ${context.t(key)}', timestamp: DateTime.now());
        final finalMessages = [...updatedMessages, errorMessage];
        final updated = AiConversation(
          id: widget.conversation.id,
          title: widget.conversation.title,
          messages: finalMessages,
          provider: widget.conversation.provider,
          model: widget.conversation.model,
          createdAt: widget.conversation.createdAt,
          updatedAt: DateTime.now(),
        );
        widget.onUpdate(updated);
      }
    } finally {
      await sub.cancel();
      await stream.close();
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _stop() {
    setState(() => _cancelled = true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final messages = widget.conversation.messages;
    final charCount = messages.fold<int>(0, (acc, m) => acc + m.content.length);

    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: c.surface, border: Border(bottom: BorderSide(color: c.bgTertiary, width: 1))),
          child: Row(
            children: [
              Icon(Icons.smart_toy_outlined, size: 18, color: c.brand),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.conversation.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary, fontSize: 13.5),
                ),
              ),
              Text(widget.conversation.provider, style: TextStyle(fontSize: 11, color: c.textMuted)),
            ],
          ),
        ),

        // Messages
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            itemCount: messages.length + (_streamingText.isNotEmpty ? 1 : 0),
            itemBuilder: (context, idx) {
              if (idx == messages.length) {
                return _Bubble(text: _streamingText, isUser: false, time: null, typing: true, context: context);
              }
              final msg = messages[idx];
              if (msg.role == 'system') return const SizedBox.shrink();
              return _Bubble(
                text: msg.content,
                isUser: msg.role == 'user',
                time: msg.timestamp,
                typing: false,
                context: context,
              );
            },
          ),
        ),

        // Input
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.bgTertiary, width: 1))),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLines: 1,
                      minLines: 1,
                      maxLength: _maxInputLength,
                      enabled: !_isLoading,
                      decoration: InputDecoration(
                        hintText: context.t('ai.input_placeholder'),
                        isDense: true,
                        counterText: '',
                        filled: true,
                        fillColor: c.bgTertiary,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _isLoading
                      ? ElevatedButton(
                          onPressed: _stop,
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade500),
                          child: Text(context.t('ai.stop')),
                        )
                      : ElevatedButton(
                          onPressed: _send,
                          child: Text(context.t('ai.send')),
                        ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${context.t('ai.provider')}: ${widget.conversation.provider}', style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                  Text('${context.t('ai.tokens')}: $charCount ${context.t('ai.chars')}', style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool isUser;
  final DateTime? time;
  final bool typing;
  final BuildContext context;
  const _Bubble({required this.text, required this.isUser, this.time, this.typing = false, required this.context});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final timeStr = time == null ? '' : '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isUser ? c.brand : c.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isUser ? 14 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 14),
          ),
          border: isUser ? null : Border.all(color: c.bgTertiary, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: TextStyle(fontSize: 13, height: 1.4, color: isUser ? c.brandInk : c.textPrimary),
            ),
            if (timeStr.isNotEmpty || typing) ...[
              const SizedBox(height: 4),
              Text(
                typing ? context.t('ai.status.thinking') : timeStr,
                style: TextStyle(fontSize: 10, color: isUser ? c.brandInk.withValues(alpha: 0.75) : c.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class AiSettingsScreen extends StatefulWidget {
  final AiSettings settings;
  const AiSettingsScreen({super.key, required this.settings});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late AiSettings _settings;
  String _activeProvider = 'openai';
  late final TextEditingController _apiKey;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _maxTokens;
  double _temperature = 0.7;
  String _defaultProvider = 'openai';
  bool _testing = false;
  bool? _testOk;
  bool _enableTools = true;
  bool _fullAccess = false;

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
    _activeProvider = _settings.defaultProvider;
    _defaultProvider = _settings.defaultProvider;
    _apiKey = TextEditingController();
    _baseUrl = TextEditingController();
    _model = TextEditingController();
    _maxTokens = TextEditingController(text: '${_settings.maxTokens}');
    _temperature = _settings.temperature;
    _enableTools = _settings.enableTools;
    _bind(_activeProvider);
    _loadFullAccess();
  }

  Future<void> _loadFullAccess() async {
    await LocalStore.instance.init();
    final value = LocalStore.instance.getBool(kAiFullAccessKey) == true;
    if (mounted) setState(() => _fullAccess = value);
  }

  void _bind(String provider) {
    final p = _settings.providers[provider] ?? AiProviderSettings();
    _apiKey.text = p.apiKey;
    _baseUrl.text = p.baseUrl ?? '';
    _model.text = p.model ?? '';
  }

  @override
  void dispose() {
    _apiKey.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _maxTokens.dispose();
    super.dispose();
  }

  AiSettings _draftSettings() {
    final p = AiProviderSettings(
      apiKey: _apiKey.text.trim(),
      baseUrl: _baseUrl.text.trim().isEmpty ? null : _baseUrl.text.trim(),
      model: _model.text.trim().isEmpty ? null : _model.text.trim(),
    );
    final copy = AiSettings.fromJson(_settings.toJson());
    copy.providers[_activeProvider] = p;
    copy.defaultProvider = _defaultProvider;
    copy.maxTokens = (int.tryParse(_maxTokens.text.trim()) ?? 1000).clamp(1, 100000);
    copy.temperature = _temperature;
    copy.enableTools = _enableTools;
    return copy;
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testOk = null;
    });
    try {
      await testAiConnection(_draftSettings(), _activeProvider);
      if (!mounted) return;
      setState(() {
        _testing = false;
        _testOk = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('ai.connected'))));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _testOk = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${context.t('ai.errors.unknown')}: $e')));
    }
  }

  Future<void> _save() async {
    final draft = _draftSettings();
    await LocalStore.instance.setBool(kAiFullAccessKey, _fullAccess);
    if (!mounted) return;
    setState(() {
      _settings = draft;
      _settings.defaultProvider = _defaultProvider;
    });
    Navigator.of(context).pop(_settings);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('ai.settings.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(context.t('ai.settings.provider'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in kProviderKeys)
                ChoiceChip(
                  label: Text(context.t('ai.providers.$p'), style: const TextStyle(fontSize: 12)),
                  selected: _activeProvider == p,
                  onSelected: (_) {
                    _bind(p);
                    setState(() => _activeProvider = p);
                  },
                  selectedColor: c.brand,
                  labelStyle: TextStyle(color: _activeProvider == p ? c.brandInk : c.textSecondary),
                  backgroundColor: c.bgTertiary,
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _apiKey,
            decoration: InputDecoration(
              labelText: context.t('ai.settings.api_key'),
              hintText: context.t('ai.settings.api_key_placeholder'),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _baseUrl,
            decoration: InputDecoration(
              labelText: context.t('ai.settings.base_url'),
              hintText: context.t('ai.settings.base_url_placeholder'),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _model,
            decoration: InputDecoration(
              labelText: context.t('ai.settings.model'),
              hintText: context.t('ai.settings.model_placeholder'),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 18),
          Text(context.t('ai.settings.default_provider'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in kProviderKeys)
                ChoiceChip(
                  label: Text(context.t('ai.providers.$p'), style: const TextStyle(fontSize: 11.5)),
                  selected: _defaultProvider == p,
                  onSelected: (_) => setState(() => _defaultProvider = p),
                  selectedColor: c.brand,
                  labelStyle: TextStyle(color: _defaultProvider == p ? c.brandInk : c.textSecondary),
                  backgroundColor: c.bgTertiary,
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _maxTokens,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.t('ai.settings.max_tokens'),
              helperText: context.t('ai.settings.max_tokens_hint'),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text(context.t('ai.settings.temperature'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary))),
              Text(_temperature.toStringAsFixed(2), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: c.brand)),
            ],
          ),
          Slider(
            value: _temperature.clamp(0.0, 2.0),
            min: 0,
            max: 2,
            divisions: 20,
            label: _temperature.toStringAsFixed(2),
            activeColor: c.brand,
            onChanged: (v) => setState(() => _temperature = v),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('ai.settings.tools'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
            subtitle: Text(context.t('ai.settings.tools_desc'), style: TextStyle(fontSize: 11, color: c.textMuted)),
            value: _enableTools,
            activeThumbColor: c.brand,
            onChanged: (v) => setState(() => _enableTools = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('ai.settings.full_access'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
            subtitle: Text(context.t('ai.settings.full_access_desc'), style: TextStyle(fontSize: 11, color: c.textMuted)),
            value: _fullAccess,
            activeThumbColor: c.brand,
            onChanged: (v) => setState(() => _fullAccess = v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _testing ? null : _testConnection,
                  icon: _testing
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(_testOk == true ? Icons.check_circle : Icons.wifi_tethering, size: 16, color: _testOk == true ? c.statusGood : c.brand),
                  label: Text(_testing ? context.t('ai.testing') : context.t('ai.test_connection')),
                ),
              ),
              if (_testOk != null) ...[
                const SizedBox(width: 10),
                Icon(_testOk! ? Icons.check_circle : Icons.error_outline, size: 20, color: _testOk! ? c.statusGood : c.statusBad),
              ],
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _save,
              child: Text(context.t('ai.settings.save')),
            ),
          ),
        ],
      ),
    );
  }
}