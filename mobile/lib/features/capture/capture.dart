import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../services/recorder.dart';

/// Returns the text to send, or null.
Future<String?> showTextSheet(BuildContext context, [String initial = '']) {
  var text = initial.length > 2000 ? initial.substring(0, 2000) : initial;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: text,
            autofocus: true,
            minLines: 2,
            maxLines: 6,
            maxLength: 2000,
            onChanged: (v) => text = v,
            decoration: InputDecoration(hintText: context.t('textHint')),
          ),
          FilledButton.icon(
            onPressed: () {
              if (text.trim().isNotEmpty) Navigator.pop(context, text.trim());
            },
            icon: const Icon(Icons.send),
            label: Text(context.t('send')),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmImage(BuildContext context, String path) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.t('sendImage')),
        content: Image.file(File(path), height: 320, fit: BoxFit.contain),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.t('send'))),
        ],
      ),
    ) ??
    false;

/// Recording starts when the sheet opens. Pops the file path, or null on cancel.
class VoiceSheet extends StatefulWidget {
  const VoiceSheet({super.key});
  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet> {
  static const _maxSeconds = 60;
  final _recorder = VoiceRecorder();
  Timer? _timer;
  int _seconds = 0;
  bool _recording = false, _denied = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    var ok = false;
    try {
      ok = await _recorder.start();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _recording = ok;
      _denied = !ok;
    });
    if (ok) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _seconds++);
        if (_seconds >= _maxSeconds) _finish();
      });
    }
  }

  Future<void> _finish() async {
    if (!_recording) return;
    _recording = false;
    _timer?.cancel();
    final path = await _recorder.stop();
    if (mounted) Navigator.pop(context, path);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose(); // also discards an unfinished recording
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_denied ? Icons.mic_off : Icons.mic, size: 56, color: Theme.of(context).colorScheme.primary),
          Text(context.t(_denied ? 'micDenied' : 'recording')),
          Text('$_seconds / $_maxSeconds s'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _denied ? null : _finish,
            icon: const Icon(Icons.stop),
            label: Text(context.t('stop')),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
        ],
      ),
    ),
  );
}
