import 'dart:io';
import 'dart:typed_data';

Future<String> buildTempAudioPath() async {
  final dir = Directory.systemTemp;
  final ts = DateTime.now().millisecondsSinceEpoch;
  return '${dir.path}${Platform.pathSeparator}toefl_speaking_$ts.wav';
}

Future<Uint8List?> readRecordedAudioBytes(String path) async {
  final file = File(path);
  if (!await file.exists()) return null;
  return file.readAsBytes();
}
