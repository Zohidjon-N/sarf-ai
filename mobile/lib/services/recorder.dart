import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records 16 kHz mono WAV, a format Gemini accepts (about 2 MB per minute).
class VoiceRecorder {
  final _recorder = AudioRecorder();

  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
      path: '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.wav',
    );
    return true;
  }

  Future<String?> stop() => _recorder.stop();

  Future<void> dispose() async {
    if (await _recorder.isRecording()) {
      final path = await _recorder.stop();
      if (path != null) await File(path).delete();
    }
    await _recorder.dispose();
  }
}
