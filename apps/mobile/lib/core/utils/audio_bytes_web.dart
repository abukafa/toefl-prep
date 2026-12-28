import 'dart:typed_data';

import 'package:dio/dio.dart';

Future<String> buildTempAudioPath() async {
  return 'toefl_speaking_${DateTime.now().millisecondsSinceEpoch}.webm';
}

Future<Uint8List?> readRecordedAudioBytes(String blobUrl) async {
  final res = await Dio().get<List<int>>(
    blobUrl,
    options: Options(responseType: ResponseType.bytes),
  );
  final data = res.data;
  if (data == null || data.isEmpty) return null;
  return Uint8List.fromList(data);
}
