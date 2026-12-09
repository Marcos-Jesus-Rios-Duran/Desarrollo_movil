import 'dart:async';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

class DictationDialog extends StatefulWidget {
  const DictationDialog({super.key});

  @override
  State<DictationDialog> createState() => _DictationDialogState();
}

class _DictationDialogState extends State<DictationDialog>
    with WidgetsBindingObserver {
  final speech = SpeechToText();
  String words = '';
  String status = 'Preparando micrófono…';
  bool closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
  }

  Future<void> _listen() async {
    try {
      final available = await speech.initialize(
        options: [SpeechToText.androidNoBluetooth],
      );
      if (!mounted || closed) return;
      if (!available) {
        setState(
          () => status =
              'Dictado no disponible. Puedes escribir las observaciones.',
        );
        return;
      }
      speech.errorListener = (_) {
        if (mounted && !closed) {
          setState(() => status = 'El dictado se interrumpió.');
        }
      };
      speech.statusListener = (value) {
        if (mounted && !closed) {
          setState(
            () => status = value == 'listening'
                ? 'Escuchando…'
                : 'Dictado terminado.',
          );
        }
      };
      await speech.listen(
        listenOptions: SpeechListenOptions(listenMode: ListenMode.dictation),
        onResult: (result) {
          if (mounted && !closed) {
            setState(() => words = result.recognizedWords);
          }
        },
      );
    } catch (_) {
      if (mounted && !closed) {
        setState(() => status = 'Micrófono no disponible.');
      }
    }
  }

  void _close([String? result]) {
    if (closed || ModalRoute.of(context)?.isCurrent != true) return;
    closed = true;
    Navigator.pop(context, result);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _close();
  }

  @override
  void dispose() {
    closed = true;
    WidgetsBinding.instance.removeObserver(this);
    speech.errorListener = null;
    speech.statusListener = null;
    unawaited(speech.cancel().catchError((_) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Dictar observaciones'),
    content: SingleChildScrollView(
      child: Text([status, if (words.isNotEmpty) words].join('\n\n')),
    ),
    actions: [
      TextButton(onPressed: _close, child: const Text('Cancelar')),
      FilledButton(
        onPressed: words.trim().isEmpty ? null : () => _close(words.trim()),
        child: const Text('Usar texto'),
      ),
    ],
  );
}
