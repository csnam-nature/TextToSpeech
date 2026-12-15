import 'package:flutter_test/flutter_test.dart';
import 'package:read_aloud/app_state.dart';
import 'package:read_aloud/engines/speech_engine.dart';
import 'package:read_aloud/reader/reader_controller.dart';
import 'package:read_aloud/settings/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_engine.dart';

Future<void> settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({'tts.text': '하나. 둘.'});
  });

  test('설정을 바꾸면 읽기와 엔진에 바로 적용', () async {
    final e = FakeEngine(voices: [
      VoiceInfo({'name': 'ko-kr-x-ism-local', 'locale': 'ko-KR'}),
    ]);
    final s = await AppSettings.load();
    final app = AppState(settings: s, reader: ReaderController(e));
    await app.loadVoices();
    await settle();
    expect(app.reader.sentences.length, 2);
    expect(e.voice?.name, 'ko-kr-x-ism-local');
    expect(e.pitch, 1.0);

    s.rate = 1.5;
    s.pitch = 1.2;
    s.gap = 0.3;
    await settle();
    expect(e.speed, 1.5);
    expect(e.pitch, closeTo(1.2, 1e-9));
    expect(app.reader.gap, const Duration(milliseconds: 300));

    // 남성을 고르면 여성 목소리의 음높이를 낮춰 대신 읽음.
    s.gender = 'M';
    await settle();
    expect(app.voiceChoice.isSubstitute, isTrue);
    expect(e.pitch, closeTo(1.2 * 0.72, 1e-9));

    s.text = '새 글입니다.';
    s.normalize = false;
    await settle();
    expect(app.reader.sentences.single.text.trim(), '새 글입니다.');
    expect(app.reader.normalizeOn, isFalse);
  });
}
