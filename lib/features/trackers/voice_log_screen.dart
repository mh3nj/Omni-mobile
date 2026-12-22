import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kRecordingsKey = 'omni_voice_recordings';
const _kCommandsKey = 'omni_voice_commands';

class _RecordingEntry {
  final String id;
  final DateTime timestamp;
  final String title;
  final String notes;
  final String audioData;
  final double durationSec;

  const _RecordingEntry({
    required this.id,
    required this.timestamp,
    required this.title,
    required this.notes,
    required this.audioData,
    required this.durationSec,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'title': title,
        'notes': notes,
        'audioData': audioData,
        'duration': durationSec,
      };

  factory _RecordingEntry.fromJson(Map<String, dynamic> j) => _RecordingEntry(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
        timestamp: DateTime.tryParse((j['timestamp'] ?? j['time'] ?? '').toString()) ?? DateTime.now(),
        title: (j['title'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        audioData: (j['audioData'] ?? '').toString(),
        durationSec: (j['duration'] as num?)?.toDouble() ?? (((j['durationMs'] as num?)?.toDouble() ?? 0) / 1000),
      );
}

class VoiceLogScreen extends StatefulWidget {
  const VoiceLogScreen({super.key});

  @override
  State<VoiceLogScreen> createState() => _VoiceLogScreenState();
}

class _VoiceLogScreenState extends State<VoiceLogScreen> {
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  final _speech = stt.SpeechToText();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  List<_RecordingEntry> _recordings = [];
  List<Map<String, dynamic>> _history = [];
  bool _loaded = false;
  bool _isRecording = false;
  bool _isPaused = false;
  DateTime? _recordStart;
  Timer? _tick;
  String? _playingId;
  bool _speechReady = false;
  bool _listening = false;
  bool _speakingSupported = true;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingId = null);
    });
    _load();
    _initSpeech();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _recorder.dispose();
    _player.dispose();
    _speech.stop();
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    try {
      final ok = await _speech.initialize(onStatus: (status) {
        if (mounted && status == 'done') setState(() => _listening = false);
      }, onError: (_) {
        if (mounted) setState(() => _listening = false);
      });
      if (mounted) {
        setState(() {
          _speechReady = ok;
          if (!ok) _speakingSupported = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _speechReady = false;
          _speakingSupported = false;
        });
      }
    }
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kRecordingsKey);
    final list = <_RecordingEntry>[];
    var migrated = false;
    for (final m in raw) {
      final entry = _RecordingEntry.fromJson(m);
      var audio = entry.audioData;
      if (audio.isEmpty && m['filePath'] != null) {
        migrated = true;
        try {
          final f = File(m['filePath'].toString());
          if (await f.exists()) audio = base64Encode(await f.readAsBytes());
        } catch (_) {}
      }
      if (m['timestamp'] == null || m['title'] == null || m['duration'] == null) migrated = true;
      list.add(_RecordingEntry(
        id: entry.id,
        timestamp: entry.timestamp,
        title: entry.title.isEmpty ? 'Recording ${DateFormat('MMM d, HH:mm').format(entry.timestamp)}' : entry.title,
        notes: entry.notes,
        audioData: audio,
        durationSec: entry.durationSec,
      ));
    }
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    if (migrated) {
      await LocalStore.instance.setList(_kRecordingsKey, list.map((e) => e.toJson()).toList());
    }
    setState(() {
      _recordings = list;
      _history = LocalStore.instance.getList(_kCommandsKey);
      _loaded = true;
    });
  }

  Future<void> _persistRecordings() async {
    await LocalStore.instance.setList(_kRecordingsKey, _recordings.map((e) => e.toJson()).toList());
  }

  Future<void> _startRecording() async {
    try {
      final ok = await _recorder.hasPermission();
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('body.mic_denied'))));
        }
        return;
      }
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/omni_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      setState(() {
        _isRecording = true;
        _isPaused = false;
        _recordStart = DateTime.now();
      });
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('voice.recording_not_available'))));
      }
    }
  }

  Future<void> _pauseRecording() async {
    try {
      await _recorder.pause();
      if (mounted) setState(() => _isPaused = true);
    } catch (_) {}
  }

  Future<void> _resumeRecording() async {
    try {
      await _recorder.resume();
      if (mounted) setState(() => _isPaused = false);
    } catch (_) {}
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _recorder.stop();
      _tick?.cancel();
      final started = _recordStart ?? DateTime.now();
      final elapsed = DateTime.now().difference(started);
      var audioData = '';
      if (path != null) {
        try {
          final f = File(path);
          if (await f.exists()) audioData = base64Encode(await f.readAsBytes());
        } catch (_) {}
      }
      if (!mounted) return;
      final title = _titleController.text.trim();
      final notes = _notesController.text.trim();
      final entry = _RecordingEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: started,
        title: title.isEmpty ? 'Recording ${DateFormat('MMM d, HH:mm').format(started)}' : title,
        notes: notes,
        audioData: audioData,
        durationSec: elapsed.inMilliseconds / 1000,
      );
      setState(() {
        _recordings.insert(0, entry);
        _isRecording = false;
        _isPaused = false;
        _recordStart = null;
        _titleController.clear();
        _notesController.clear();
      });
      await _persistRecordings();
      if (path != null) {
        try {
          final f = File(path);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _isPaused = false;
        });
      }
    }
  }

  Future<void> _togglePlay(_RecordingEntry entry) async {
    if (_playingId == entry.id) {
      await _player.stop();
      if (mounted) setState(() => _playingId = null);
      return;
    }
    if (entry.audioData.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('voice.file_not_found'))));
      }
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/omni_play_${entry.id}.m4a');
      await file.writeAsBytes(base64Decode(entry.audioData), flush: true);
      await _player.stop();
      await _player.play(DeviceFileSource(file.path));
      if (mounted) setState(() => _playingId = entry.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('voice.file_not_found'))));
      }
    }
  }

  Future<void> _deleteRecording(_RecordingEntry entry) async {
    final c = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(context.t('backup.delete')),
        content: Text(entry.title),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.t('common.cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(context.t('backup.delete'))),
        ],
      ),
    );
    if (ok != true) return;
    if (_playingId == entry.id) {
      await _player.stop();
      _playingId = null;
    }
    setState(() => _recordings.removeWhere((r) => r.id == entry.id));
    await _persistRecordings();
  }

  String _fmtDuration(double seconds) {
    final s = seconds.round().clamp(0, 86400 * 365);
    final m = s ~/ 60;
    final r = s % 60;
    return '$m:${r.toString().padLeft(2, '0')}';
  }

  String _normalizeDigits(String input) {
    const fa = '۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩';
    const en = '01234567890123456789';
    final b = StringBuffer();
    for (final ch in input.split('')) {
      final idx = fa.indexOf(ch);
      b.write(idx >= 0 ? en[idx] : ch);
    }
    return b.toString();
  }

  Future<void> _toggleListening() async {
    if (!_speakingSupported) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('voice.not_supported'))));
      return;
    }
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!_speechReady) {
      await _initSpeech();
      if (!_speechReady) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('voice.not_supported'))));
        return;
      }
    }
    setState(() => _listening = true);
    try {
      await _speech.listen(
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 3),
        partialResults: false,
        onResult: (result) {
          if (!result.finalResult) return;
          _speech.stop();
          if (mounted) setState(() => _listening = false);
          _handleSpokenText(result.recognizedWords);
        },
      );
    } catch (_) {
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _handleSpokenText(String text) async {
    final action = await _applyVoiceCommand(text);
    if (!mounted) return;
    if (!action) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('voice.not_recognized'))));
    }
  }

  Future<bool> _applyVoiceCommand(String rawText) async {
    final text = _normalizeDigits(rawText).toLowerCase().trim();
    if (text.isEmpty) return false;
    final now = DateTime.now();
    final iso = now.toIso8601String();
    final id = now.millisecondsSinceEpoch.toString();
    final date = DateFormat('yyyy-MM-dd').format(now);
    final hm = DateFormat('HH:mm').format(now);
    await LocalStore.instance.init();

    String? action;
    String? value;
    String? display;

    final bpMatch = RegExp(r'(\d{2,3})\s*(?:over|on|/|روی|به)\s*(\d{2,3})').firstMatch(text);
    final glucoseMatch = RegExp(r'(?:glucose|sugar|قند|گلوکز)\D{0,12}(\d+(?:\.\d+)?)').firstMatch(text);
    final waterGlass = RegExp(r'(\d+(?:\.\d+)?)\s*(?:glass|glasses|cup|cups|لیوان|لیوان آب)').firstMatch(text);
    final waterMl = RegExp(r'(\d+)\s*ml').firstMatch(text);
    final walkMatch = RegExp(r'(?:walk|walked|walking|پیاده)\D{0,12}(\d+)').firstMatch(text);

    if (bpMatch != null && (text.contains('bp') || text.contains('blood') || text.contains('pressure') || text.contains('فشار') || text.contains('فشار خون'))) {
      final sys = int.parse(bpMatch.group(1)!);
      final dia = int.parse(bpMatch.group(2)!);
      if (sys >= 40 && dia >= 20) {
        await OmniData.appendEntry('omni_bp', {
          'id': id,
          'systolic': sys,
          'diastolic': dia,
          'date': date,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
        });
        action = 'bp';
        value = '$sys/$dia';
        display = '$sys/$dia mmHg';
      }
    } else if (glucoseMatch != null) {
      final v = double.tryParse(glucoseMatch.group(1)!) ?? 0;
      if (v > 0) {
        final unit = LocalStore.instance.getString('omni_glucose_unit') ?? 'mg/dL';
        await OmniData.appendEntry('omni_glucose', {
          'id': id,
          'value': v,
          'type': now.hour < 10 ? 'fasting' : 'post_meal',
          'unit': unit,
          'date': date,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
          'notes': '',
        });
        action = 'glucose';
        value = '$v';
        display = '$v $unit';
      }
    } else if (waterGlass != null || waterMl != null || ((text.contains('water') || text.contains('آب')) && (text.contains('drank') || text.contains('drink') || text.contains('خوندم') || text.contains('نوشیدم')))) {
      int amount;
      if (waterGlass != null) {
        amount = (double.parse(waterGlass.group(1)!) * 250).round();
      } else if (waterMl != null) {
        amount = int.parse(waterMl.group(1)!);
      } else {
        amount = 250;
      }
      if (amount > 0) {
        await OmniData.appendEntry('omni_water', {
          'id': id,
          'amount': amount,
          'date': date,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
        });
        action = 'water';
        value = '$amount';
        display = '$amount ml';
      }
    } else if (walkMatch != null) {
      final minutes = int.tryParse(walkMatch.group(1)!) ?? 30;
      if (minutes > 0) {
        await OmniData.appendEntry('omni_activity', {
          'id': id,
          'date': date,
          'type': 'walking',
          'duration': minutes,
          'intensity': 'moderate',
          'calories': (minutes * 4.5).round(),
          'timestamp': iso,
          'updatedAt': iso,
          'notes': rawText,
        });
        action = 'walk';
        value = '$minutes';
        display = '$minutes ${context.t('voice.minutes')}';
      }
    }

    if (action == null) return false;

    final historyEntry = {
      'id': id,
      'text': rawText,
      'action': action,
      'value': value ?? '',
      'timestamp': iso,
      'date': date,
    };
    final history = [...LocalStore.instance.getList(_kCommandsKey), historyEntry];
    await LocalStore.instance.setList(_kCommandsKey, history.take(100).toList());
    if (!mounted) return true;
    {
      setState(() => _history = history.take(100).toList());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${context.t('voice.logged_$action')} $display')),
      );
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final elapsed = _recordStart != null ? DateTime.now().difference(_recordStart!).inMilliseconds / 1000 : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.mic, color: c.brand, size: 19),
            ),
            const SizedBox(width: 10),
            Text(context.t('voice.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 16),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titleController,
                enabled: !_isRecording,
                decoration: InputDecoration(hintText: context.t('voice.recording_title'), isDense: true),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesController,
                enabled: !_isRecording,
                maxLines: 2,
                decoration: InputDecoration(hintText: context.t('voice.recording_notes'), isDense: true),
              ),
              const SizedBox(height: 14),
              _Waveform(active: _isRecording && !_isPaused, seed: _recordStart?.millisecondsSinceEpoch ?? 7),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  _isRecording
                      ? (_isPaused ? context.t('voice.paused') : '${context.t('voice.recording')} ${_fmtDuration(elapsed)}')
                      : context.t('voice.tap_to_record'),
                  style: TextStyle(fontSize: 13, color: _isRecording ? Colors.red : c.textSecondary, fontWeight: _isRecording ? FontWeight.w600 : FontWeight.normal),
                ),
              ),
              const SizedBox(height: 12),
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
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      color: _isRecording ? (_isPaused ? Colors.orange : Colors.red) : c.brand,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (_isRecording ? (_isPaused ? Colors.orange : Colors.red) : c.brand).withValues(alpha: 0.3),
                          blurRadius: 16,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Icon(
                      _isRecording ? (_isPaused ? Icons.play_arrow : Icons.pause) : Icons.mic,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                ),
              ),
              if (_isRecording) ...[
                const SizedBox(height: 12),
                Center(
                  child: ElevatedButton.icon(
                    onPressed: _stopRecording,
                    icon: const Icon(Icons.stop, size: 18),
                    label: Text(context.t('voice.stop')),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                  ),
                ),
              ],
              const Divider(height: 26),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _toggleListening,
                      icon: Icon(_listening ? Icons.graphic_eq : Icons.record_voice_over_outlined, size: 17),
                      label: Text(_listening ? context.t('voice.listening') : context.t('voice.tap_to_speak'), style: const TextStyle(fontSize: 12.5)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(context.t('voice.examples_title'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textMuted)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final k in const ['water', 'glucose', 'bp', 'walk'])
                    ActionChip(
                      label: Text(context.t('voice.examples.$k'), style: const TextStyle(fontSize: 11)),
                      onPressed: () => _applyVoiceCommand(context.t('voice.examples.$k')),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(context.t('voice.recordings'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_recordings.isEmpty)
          OmniCard(child: Text(context.t('voice.no_recordings'), style: TextStyle(color: c.textMuted, fontSize: 12.5)))
        else
          for (final r in _recordings)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => _togglePlay(r),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: _playingId == r.id ? c.brand : c.bgTertiary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(_playingId == r.id ? Icons.stop : Icons.play_arrow, color: _playingId == r.id ? Colors.white : c.textSecondary, size: 20),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                              const SizedBox(height: 2),
                              Text(
                                '${DateFormat('MMM d, HH:mm').format(r.timestamp)} · ${context.t('voice.duration')}: ${_fmtDuration(r.durationSec)}',
                                style: TextStyle(fontSize: 11, color: c.textTertiary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline, color: c.textMuted, size: 18),
                          onPressed: () => _deleteRecording(r),
                        ),
                      ],
                    ),
                    if (r.notes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(r.notes, style: TextStyle(fontSize: 12, color: c.textSecondary)),
                    ],
                  ],
                ),
              ),
            ),
        if (_history.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(context.t('voice.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
          const SizedBox(height: 8),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final h in _history.reversed.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline, size: 14, color: c.statusGood),
                        const SizedBox(width: 8),
                        Expanded(child: Text((h['text'] ?? '').toString(), style: TextStyle(fontSize: 12, color: c.textSecondary))),
                        Text(DateFormat('HH:mm').format(DateTime.tryParse((h['timestamp'] ?? '').toString()) ?? DateTime.now()), style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.tips_and_updates_outlined, size: 17, color: c.brand),
                  const SizedBox(width: 8),
                  Text(context.t('voice.guide_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                ],
              ),
              const SizedBox(height: 6),
              Text(context.t('voice.guide_text'), style: TextStyle(fontSize: 12, color: c.textSecondary, height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Waveform extends StatefulWidget {
  final bool active;
  final int seed;
  const _Waveform({required this.active, required this.seed});

  @override
  State<_Waveform> createState() => _WaveformState();
}

class _WaveformState extends State<_Waveform> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _Waveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 46,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(painter: _WaveformPainter(phase: _controller.value, active: widget.active, color: c.brand, seed: widget.seed)),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final double phase;
  final bool active;
  final Color color;
  final int seed;
  const _WaveformPainter({required this.phase, required this.active, required this.color, required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    const bars = 42;
    final w = size.width / bars;
    final paint = Paint()
      ..color = color.withValues(alpha: active ? 0.85 : 0.35)
      ..strokeWidth = math.max(2, w * 0.55)
      ..strokeCap = StrokeCap.round;
    final t = DateTime.now().millisecondsSinceEpoch / 220.0;
    for (var i = 0; i < bars; i++) {
      final base = active ? (0.35 + 0.65 * ((math.sin((i + t) * 0.7) + 1) / 2)) : (0.25 + 0.5 * ((math.sin((i + seed % 13) * 0.9) + 1) / 2));
      final h = (size.height * 0.8 * base).clamp(4.0, size.height * 0.9);
      final x = i * w + w / 2;
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) => true;
}
