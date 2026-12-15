import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:read_aloud/engines/speech_engine.dart';
import 'package:read_aloud/playback/background.dart';
import 'package:read_aloud/reader/reader_controller.dart';

import 'fake_engine.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

const para = '하나입니다. 둘입니다. 셋입니다.\n\n넷째 문단입니다.';

void main() {
  // 기기 음성(한 문장씩)과 Azure·Gemini(묶어 읽기·미리 받기)를 같은 연결부로 시험.
  final engines = <String, FakeEngine Function()>{
    '기기 음성': FakeEngine.new,
    'Azure': () => FakeCloudEngine(),
    'Gemini': () => FakeCloudEngine(group: 300),
  };

  for (final MapEntry(key: name, value: make) in engines.entries) {
    test('$name: 잠금 화면 버튼으로 일시정지·이어 읽기·다음 문장·정지', () async {
      final e = make();
      final r = ReaderController(e);
      final h = ReaderAudioHandler(r);
      await r.setText(para);

      await h.play();
      expect(h.playbackState.value.playing, isTrue);
      expect(
        h.mediaItem.value!.artist,
        name == 'Gemini' ? '문장 1~3/4' : '문장 1/4',
      );

      await h.pause();
      expect(r.state, ReaderState.paused);
      expect(h.playbackState.value.playing, isFalse);

      await h.play();
      expect(r.state, ReaderState.playing);
      expect(e.spoken.last, isNotEmpty);

      await h.skipToNext();
      await settle();
      final gemini = name == 'Gemini';
      expect(h.mediaItem.value!.artist, gemini ? '문장 4/4' : '문장 2/4');
      expect(h.mediaItem.value!.title, gemini ? '넷째 문단입니다.' : '둘입니다.');

      // 끝까지 읽으면 멈춤 상태로.
      for (var k = 0; k < 4 && r.state == ReaderState.playing; k++) {
        e.finish();
        await settle();
        await settle();
      }
      expect(r.state, ReaderState.idle);
      expect(h.playbackState.value.processingState, AudioProcessingState.idle);
      await h.stop();
    });
  }

  test('Gemini가 오류로 멈추면 잠금 화면에 이유를 보여 줌', () async {
    final e = FakeCloudEngine(group: 300)..error = 'Gemini 요청 한도에 걸렸어요.';
    final r = ReaderController(e);
    final h = ReaderAudioHandler(r);
    await r.setText(para);
    await h.play();
    e.finish(SpeakEnd.error);
    await settle();
    expect(h.playbackState.value.playing, isFalse);
    expect(h.mediaItem.value!.title, 'Gemini 요청 한도에 걸렸어요.');
    expect(h.mediaItem.value!.artist, '문장 1~3/4에서 멈춤');

    // 고친 뒤 잠금 화면에서 다시 재생하면 그 묶음 처음부터.
    e.error = null;
    await h.play();
    expect(r.state, ReaderState.playing);
    expect(h.mediaItem.value!.title, '하나입니다.');
    await h.stop();
  });
}
