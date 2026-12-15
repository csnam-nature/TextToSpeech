// StreamAudioSource는 just_audio에서 '실험 중' 표시가 붙어 있지만, 받은 바이트를
// 파일 없이 재생하는 공식 방법이라 씁니다(웹은 data URL, 휴대폰은 내부 프록시).
// ignore_for_file: experimental_member_use

import 'dart:async';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

/// 받은 음성 바이트를 소리로 냅니다. 시험에서는 가짜로 바꿉니다.
abstract class AudioOut {
  /// [bytes]를 [speed] 배속으로 끝까지 재생. 끝까지 들으면 true, [stop]으로 멈추면 false.
  Future<bool> play(Uint8List bytes, String mime, double speed);

  Future<void> stop();
}

/// just_audio로 재생. 웹·안드로이드·아이폰 모두 같은 코드입니다.
class JustAudioOut implements AudioOut {
  // 전화·이어폰 빠짐 처리는 앱의 오디오 세션 연결부(playback/background.dart)가
  // 한곳에서 맡습니다. just_audio도 따로 멈추고 다시 틀면 같은 문장이 겹쳐 나올 수 있어 끕니다.
  final AudioPlayer _player = AudioPlayer(handleInterruptions: false);
  Completer<bool>? _done;
  StreamSubscription<PlayerState>? _sub;

  @override
  Future<bool> play(Uint8List bytes, String mime, double speed) async {
    await stop();
    final done = Completer<bool>();
    _done = done;
    await _player.setAudioSource(_BytesSource(bytes, mime));
    if (!identical(_done, done)) return false;
    // 속도를 바꿔도 음높이는 그대로(just_audio 기본).
    await _player.setSpeed(speed);
    _sub = _player.playerStateStream.listen(
      (s) {
        if (s.processingState == ProcessingState.completed &&
            !done.isCompleted) {
          done.complete(true);
        }
      },
      onError: (Object e, StackTrace st) {
        if (!done.isCompleted) done.completeError(e, st);
      },
    );
    unawaited(
      _player.play().catchError((Object e, StackTrace st) {
        if (!done.isCompleted) done.completeError(e, st);
      }),
    );
    return done.future;
  }

  @override
  Future<void> stop() async {
    final d = _done;
    _done = null;
    await _sub?.cancel();
    _sub = null;
    if (d != null && !d.isCompleted) d.complete(false);
    await _player.stop();
  }
}

class _BytesSource extends StreamAudioSource {
  _BytesSource(this.bytes, this.mime);

  final Uint8List bytes;
  final String mime;

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final s = start ?? 0;
    final e = end ?? bytes.length;
    return StreamAudioResponse(
      sourceLength: bytes.length,
      contentLength: e - s,
      offset: s,
      stream: Stream.value(bytes.sublist(s, e)),
      contentType: mime,
    );
  }
}
