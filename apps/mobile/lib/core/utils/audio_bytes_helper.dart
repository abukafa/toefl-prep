import 'dart:typed_data';

import 'audio_bytes_web.dart' if (dart.library.io) 'audio_bytes_io.dart'
    as impl;

/// Builds a platform-safe temporary path for `AudioRecorder.start`.
Future<String> buildTempAudioPath() => impl.buildTempAudioPath();

/// Reads recorded audio bytes from either a local file path (IO) or a
/// browser blob URL (Web).
Future<Uint8List?> readRecordedAudioBytes(String pathOrUrl) =>
    impl.readRecordedAudioBytes(pathOrUrl);
