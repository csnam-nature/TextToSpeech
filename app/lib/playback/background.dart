import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';

import '../reader/reader_controller.dart';

/// 잠금 화면·알림·이어폰 버튼과 읽기 진행을 잇는 연결부.
class ReaderAudioHandler extends BaseAudioHandler {
  ReaderAudioHandler(this.reader) {
    reader.addListener(_sync);
    _sync();
  }

  final ReaderController reader;
  String _lastKey = '';

  @override
  Future<void> play() async {
    reader.log('잠금 화면/이어폰: 재생');
    if (reader.state == ReaderState.paused) {
      await reader.resume(reason: '잠금 화면·이어폰');
    } else {
      await reader.play();
    }
  }

  @override
  Future<void> pause() => reader.pause(reason: '잠금 화면·이어폰');

  @override
  Future<void> stop() async {
    await reader.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() => reader.next();

  @override
  Future<void> skipToPrevious() => reader.previous();

  @override
  Future<void> click([MediaButton button = MediaButton.media]) {
    reader.log('이어폰 버튼 눌림: ${button.name}');
    return super.click(button);
  }

  void _sync() {
    final s = reader.state;
    final i = reader.index;
    final end = reader.indexEnd;
    final n = reader.sentences.length;
    final error = s == ReaderState.paused ? reader.errorText : null;
    final key = '$s|$i|$end|$n|$error';
    if (key == _lastKey) return;
    _lastKey = key;

    final playing = s == ReaderState.playing;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 3],
        processingState: s == ReaderState.idle
            ? AudioProcessingState.idle
            : AudioProcessingState.ready,
        playing: playing,
      ),
    );
    if (n > 0) {
      mediaItem.add(nowReading(reader));
    }
  }
}

/// 잠금 화면·알림에 보일 내용. Gemini처럼 여러 문장을 한 번에 읽으면 "문장 3~5/11",
/// 오류로 멈추면 그 이유를 보여 줍니다.
MediaItem nowReading(ReaderController reader) {
  final n = reader.sentences.length;
  final i = reader.index.clamp(0, n - 1);
  final end = reader.indexEnd.clamp(i + 1, n);
  final text = reader.originalSentences[i].text.trim();
  final which = end > i + 1 ? '문장 ${i + 1}~$end/$n' : '문장 ${i + 1}/$n';
  final error = reader.state == ReaderState.paused ? reader.errorText : null;
  return MediaItem(
    id: 'reader',
    title: error ?? (text.length > 60 ? '${text.substring(0, 60)}…' : text),
    artist: error != null ? '$which에서 멈춤' : which,
    album: '문장 읽어 주기',
  );
}

/// 전화·알람 같은 다른 소리와 이어폰 빠짐을 처리합니다.
Future<void> wireAudioSession(ReaderController reader) async {
  final session = await AudioSession.instance;
  await session.configure(
    const AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playback,
      avAudioSessionCategoryOptions:
          AVAudioSessionCategoryOptions.allowBluetoothA2dp,
      avAudioSessionMode: AVAudioSessionMode.spokenAudio,
      androidAudioAttributes: AndroidAudioAttributes(
        contentType: AndroidAudioContentType.speech,
        usage: AndroidAudioUsage.media,
      ),
      androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
      androidWillPauseWhenDucked: true,
    ),
  );

  var pausedByInterruption = false;
  session.interruptionEventStream.listen((e) {
    if (e.begin) {
      if (reader.state == ReaderState.playing) {
        pausedByInterruption = true;
        reader.pause(reason: '다른 소리가 끼어듦(${e.type.name})');
      }
    } else {
      reader.log('끼어든 소리 끝남(${e.type.name})');
      if (pausedByInterruption && e.type != AudioInterruptionType.unknown) {
        reader.resume(reason: '끼어든 소리 끝남');
      }
      pausedByInterruption = false;
    }
  });
  session.becomingNoisyEventStream.listen((_) {
    pausedByInterruption = false;
    reader.pause(reason: '이어폰 빠짐');
  });

  ReaderState? last;
  reader.addListener(() {
    final s = reader.state;
    if (s == last) return;
    last = s;
    if (s == ReaderState.playing) {
      unawaited(
        session.setActive(true).then((ok) {
          if (!ok) reader.log('오디오 포커스를 얻지 못함');
        }),
      );
    }
  });
}
