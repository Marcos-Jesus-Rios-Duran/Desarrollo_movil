import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class VoiceNoteDialog extends StatefulWidget {
  const VoiceNoteDialog({super.key});

  @override
  State<VoiceNoteDialog> createState() => _VoiceNoteDialogState();
}

enum _Stage { preparing, recording, ready, playing, failed }

class _VoiceNoteDialogState extends State<VoiceNoteDialog>
    with WidgetsBindingObserver {
  final recorder = AudioRecorder();
  AudioPlayer? player;
  final elapsed = Stopwatch();
  late Future<void> operation;
  StreamSubscription<void>? playback;
  Timer? ticker;
  File? file;
  var stage = _Stage.preparing;
  bool working = false;
  bool closing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    operation = _run(_start);
  }

  Future<void> _play() async {
    final output = player ??= AudioPlayer();
    playback ??= output.onPlayerComplete.listen(
      (_) {
        if (mounted && !closing) setState(() => stage = _Stage.ready);
      },
      onError: (Object error) {
        if (mounted && !closing) setState(() => stage = _Stage.failed);
      },
    );
    stage = _Stage.playing;
    await output.play(DeviceFileSource(file!.path));
  }

  Future<void> _run(Future<void> Function() task) async {
    if (working) return;
    setState(() => working = true);
    try {
      await task();
    } catch (_) {
      if (mounted) setState(() => stage = _Stage.failed);
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> _start() async {
    final cache = await getTemporaryDirectory();
    if (!mounted || closing) return;
    final clip = File(
      '${cache.path}/nota-${DateTime.now().microsecondsSinceEpoch}.m4a',
    );
    file = clip;
    await recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
      path: clip.path,
    );
    if (!mounted || closing) return;
    elapsed.start();
    stage = _Stage.recording;
    ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  Future<void> _stop() async {
    final path = await recorder.stop();
    elapsed.stop();
    ticker?.cancel();
    if (mounted) stage = path == null ? _Stage.failed : _Stage.ready;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        ModalRoute.of(context)?.isCurrent == true) {
      _closeResources();
      Navigator.pop(context);
    }
  }

  Future<void> _release() async {
    await operation;
    try {
      try {
        if (stage == _Stage.recording) await recorder.cancel();
      } finally {
        await recorder.dispose();
      }
    } finally {
      try {
        await player?.dispose();
      } finally {
        final clip = file;
        if (clip != null && await clip.exists()) await clip.delete();
      }
    }
  }

  void _closeResources() {
    if (closing) return;
    closing = true;
    ticker?.cancel();
    playback?.cancel();
    unawaited(_release());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _closeResources();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = elapsed.elapsed.inSeconds;
    final theme = Theme.of(context);
    return AlertDialog(
      icon: Icon(Icons.graphic_eq_rounded, color: theme.colorScheme.primary),
      title: const Text('Nota de voz'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
            style: theme.textTheme.displaySmall,
          ),
          const SizedBox(height: 8),
          Text(switch (stage) {
            _Stage.preparing => 'Preparando el micrófono…',
            _Stage.recording => 'Grabando…',
            _Stage.ready => 'Grabación lista para escuchar.',
            _Stage.playing => 'Reproduciendo…',
            _Stage.failed => 'No se pudo usar el audio en este dispositivo.',
          }, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          const Text(
            'Al cerrar se descarta la nota.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
        if (stage == _Stage.recording)
          FilledButton.icon(
            onPressed: working ? null : () => operation = _run(_stop),
            icon: const Icon(Icons.stop),
            label: const Text('Detener'),
          ),
        if (stage == _Stage.ready)
          FilledButton.icon(
            onPressed: working ? null : () => operation = _run(_play),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Escuchar'),
          ),
      ],
    );
  }
}
