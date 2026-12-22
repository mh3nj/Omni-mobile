import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kRecordingsKey = 'omni_voice_recordings';

class _RecordingEntry {
  final String id;
  final String? filePath;
  final DateTime time;
  final Duration duration;

  _RecordingEntry({required this.id, this.filePath, required this.time, required this.duration});

  Map<String, dynamic> toJson() => {
    'id': id,
    'filePath': filePath,
    'time': time.toIso8601String(),
    'durationMs': duration.inMilliseconds,
  };

  factory _RecordingEntry.fromJson(Map<String, dynamic> j) => _RecordingEntry(
    id: j['id'] as String,
    filePath: j['filePath'] as String?,
    time: DateTime.parse(j['time'] as String),
    duration: Duration(milliseconds: j['durationMs'] as int? ?? 0),
  );
}

class VoiceLogScreen extends StatefulWidget {
  const VoiceLogScreen({super.key});

  @override
  State<VoiceLogScreen> createState() => _VoiceLogScreenState();
}

class _VoiceLogScreenState extends State<VoiceLogScreen> {
  static const _channel = MethodChannel('omni_voice_recorder');
  List<_RecordingEntry> _recordings = [];
  bool _loaded = false;
  bool _isRecording = false;
  bool _isPaused = false;
  DateTime? _recordStartTime;
  String? _currentlyPlayingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kRecordingsKey);
    setState(() {
      _recordings = raw.map(_RecordingEntry.fromJson).toList()
        ..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persistRecordings() async {
    await LocalStore.instance.setList(
      _kRecordingsKey,
      _recordings.map((e) => e.toJson()).toList(),
    );
  }

  Future<void> _startRecording() async {
    try {
      await _channel.invokeMethod('startRecording');
      setState(() {
        _isRecording = true;
        _isPaused = false;
        _recordStartTime = DateTime.now();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('voice.recording_not_available'))),
        );
      }
    }
  }

  Future<void> _pauseRecording() async {
    try {
      await _channel.invokeMethod('pauseRecording');
      setState(() => _isPaused = true);
    } catch (_) {}
  }

  Future<void> _resumeRecording() async {
    try {
      await _channel.invokeMethod('resumeRecording');
      setState(() => _isPaused = false);
    } catch (_) {}
  }

  Future<void> _stopRecording() async {
    try {
      final result = await _channel.invokeMethod<String>('stopRecording');
      final elapsed = _recordStartTime != null
          ? DateTime.now().difference(_recordStartTime!)
          : Duration.zero;

      final entry = _RecordingEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        filePath: result,
        time: _recordStartTime ?? DateTime.now(),
        duration: elapsed,
      );

      setState(() {
        _recordings.insert(0, entry);
        _isRecording = false;
        _isPaused = false;
        _recordStartTime = null;
      });

      await _persistRecordings();
    } catch (e) {
      setState(() {
        _isRecording = false;
        _isPaused = false;
        _recordStartTime = null;
      });
    }
  }

  Future<void> _playRecording(_RecordingEntry entry) async {
    if (_currentlyPlayingId == entry.id) {
      try { await _channel.invokeMethod('stopPlayback'); } catch (_) {}
      setState(() => _currentlyPlayingId = null);
      return;
    }

    if (entry.filePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('voice.file_not_found'))),
      );
      return;
    }

    setState(() => _currentlyPlayingId = entry.id);
    try {
      await _channel.invokeMethod('playRecording', {'path': entry.filePath});
    } catch (_) {}

    Future.delayed(entry.duration + const Duration(milliseconds: 500), () {
      if (mounted && _currentlyPlayingId == entry.id) {
        setState(() => _currentlyPlayingId = null);
      }
    });
  }

  Future<void> _deleteRecording(_RecordingEntry entry) async {
    if (entry.filePath != null) {
      try { await _channel.invokeMethod('deleteRecording', {'path': entry.filePath}); } catch (_) {}
    }

    setState(() {
      _recordings.removeWhere((r) => r.id == entry.id);
    });
    await _persistRecordings();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('voice.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('voice.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.bgTertiary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.mic, color: c.brand, size: 19),
                ),
                const SizedBox(width: 12),
                Text(
                  context.t('voice.title'),
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 20),

            Center(
              child: GestureDetector(
                onTap: () {
                  if (_isRecording) {
                    if (_isPaused) {
                      _resumeRecording();
                    } else {
                      _pauseRecording();
                    }
                  } else {
                    _startRecording();
                  }
                },
                onLongPress: _isRecording ? _stopRecording : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: _isRecording ? (_isPaused ? Colors.orange : Colors.red) : c.brand,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (_isRecording
                                ? (_isPaused ? Colors.orange : Colors.red)
                                : c.brand)
                            .withValues(alpha: 0.3),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(
                    _isRecording ? (_isPaused ? Icons.play_arrow : Icons.stop) : Icons.mic,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                _isRecording
                    ? (_isPaused ? context.t('voice.paused') : context.t('voice.recording'))
                    : context.t('voice.tap_to_record'),
                style: TextStyle(
                  fontSize: 14,
                  color: _isRecording ? Colors.red : c.textSecondary,
                  fontWeight: _isRecording ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),

            if (_isRecording) ...[
              const SizedBox(height: 16),
              Center(
                child: ElevatedButton.icon(
                  onPressed: _stopRecording,
                  icon: const Icon(Icons.stop, size: 18),
                  label: Text(context.t('voice.stop')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),
            Text(
              context.t('voice.quick_actions'),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
              children: [
                _QuickActionCard(
                  icon: Icons.water_drop_outlined,
                  label: context.t('voice.logged_water'),
                  color: Colors.blue,
                  onTap: () => _logQuickAction('water'),
                ),
                _QuickActionCard(
                  icon: Icons.bloodtype_outlined,
                  label: context.t('voice.logged_glucose'),
                  color: Colors.red,
                  onTap: () => _logQuickAction('glucose'),
                ),
                _QuickActionCard(
                  icon: Icons.favorite_border,
                  label: context.t('voice.logged_bp'),
                  color: Colors.pink,
                  onTap: () => _logQuickAction('bp'),
                ),
                _QuickActionCard(
                  icon: Icons.directions_walk_outlined,
                  label: context.t('voice.logged_walk'),
                  color: Colors.green,
                  onTap: () => _logQuickAction('walk'),
                ),
              ],
            ),

            const SizedBox(height: 24),
            Text(
              context.t('voice.recordings'),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary),
            ),
            const SizedBox(height: 10),

            if (_recordings.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(context.t('voice.no_recordings'), style: TextStyle(color: c.textMuted)),
                ),
              )
            else
              Column(
                children: [
                  for (final recording in _recordings.take(20))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _RecordingCard(
                        recording: recording,
                        isPlaying: _currentlyPlayingId == recording.id,
                        formatDuration: _formatDuration,
                        onPlay: () => _playRecording(recording),
                        onDelete: () => _deleteRecording(recording),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _logQuickAction(String action) async {
    final now = DateTime.now();
    final id = now.microsecondsSinceEpoch.toString();

    switch (action) {
      case 'water':
        final water = LocalStore.instance.getList('omni_water');
        water.insert(0, {'id': id, 'amountMl': 250, 'time': now.toIso8601String()});
        await LocalStore.instance.setList('omni_water', water);
        break;
      case 'walk':
        final activity = LocalStore.instance.getList('omni_activity');
        activity.insert(0, {
          'id': id, 'durationMin': 15, 'intensity': 'light',
          'calories': null, 'time': now.toIso8601String(),
        });
        await LocalStore.instance.setList('omni_activity', activity);
        break;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('voice.logged_$action'))),
      );
    }
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OmniCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const Spacer(),
          Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: c.textPrimary)),
        ],
      ),
    );
  }
}

class _RecordingCard extends StatelessWidget {
  final _RecordingEntry recording;
  final bool isPlaying;
  final String Function(Duration) formatDuration;
  final VoidCallback onPlay;
  final VoidCallback onDelete;

  const _RecordingCard({
    required this.recording,
    required this.isPlaying,
    required this.formatDuration,
    required this.onPlay,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OmniCard(
      child: Row(
        children: [
          GestureDetector(
            onTap: onPlay,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isPlaying ? c.brand : c.bgTertiary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isPlaying ? Icons.stop : Icons.play_arrow,
                color: isPlaying ? Colors.white : c.textSecondary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('MMM d, HH:mm').format(recording.time),
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  '${context.t('voice.duration')}: ${formatDuration(recording.duration)}',
                  style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline, color: c.textMuted, size: 18),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
