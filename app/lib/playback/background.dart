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
  int _lastIndex = -1;
  ReaderState? _lastState;
  int _lastCount = -1;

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
    final n = reader.sentences.length;
    if (s == _lastState && i == _lastIndex && n == _lastCount) return;
    _lastState = s;
    _lastIndex = i;
    _lastCount = n;

    final playing = s == ReaderState.playing;
    playbackState.add(PlaybackState(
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
    ));
    if (n > 0) {
      final text = reader.originalSentences[i.clamp(0, n - 1)].text.trim();
      mediaItem.add(MediaItem(
        id: 'reader',
        title: text.length > 60 ? '${text.substring(0, 60)}…' : text,
        artist: '문장 ${i + 1}/$n',
        album: '문장 읽어 주기',
      ));
    }
  }
}

/// 전화·알람 같은 다른 소리와 이어폰 빠짐을 처리합니다.
Future<void> wireAudioSession(ReaderController reader) async {
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration(
    avAudioSessionCategory: AVAudioSessionCategory.playback,
    avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.allowBluetoothA2dp,
    avAudioSessionMode: AVAudioSessionMode.spokenAudio,
    androidAudioAttributes: AndroidAudioAttributes(
      contentType: AndroidAudioContentType.speech,
      usage: AndroidAudioUsage.media,
    ),
    androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
    androidWillPauseWhenDucked: true,
  ));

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
      unawaited(session.setActive(true).then((ok) {
        if (!ok) reader.log('오디오 포커스를 얻지 못함');
      }));
    }
  });
}
