import 'package:flutter_test/flutter_test.dart';
import 'package:ko_text/ko_text.dart';
import 'package:read_aloud/reader/sample_text.dart';
import 'package:read_aloud/settings/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 앱을 껐다 켠 것처럼: 저장된 값만 남기고 새로 불러옵니다.
Future<AppSettings> restart() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = {for (final k in prefs.getKeys()) k: prefs.get(k)!};
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues(saved);
  return AppSettings.load();
}

void main() {
  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
  });

  test('처음 켜면 웹과 같은 기본값', () async {
    final s = await AppSettings.load();
    expect(s.text, sampleText);
    expect(s.normalize, isTrue);
    expect(s.dict, defaultReadingDict);
    expect((s.rate, s.pitch, s.gap), (1.0, 1.0, 0.0));
    expect(s.gender, 'F');
    expect(s.engine, EngineKind.device);
  });

  test('바꾼 글과 설정은 다시 켜도 남음', () async {
    final s = await AppSettings.load();
    s.text = '다시 켜도 남는 글.';
    s.normalize = false;
    s.dict = 'EV=이브이';
    s.rate = 1.37;
    s.pitch = 0.8;
    s.gap = 0.5;
    s.gender = 'M';
    s.setVoiceFor('M', 'ko-kr-x-kod-local');
    s.setVoiceFor('F', 'ko-kr-x-ism-local');

    final t = await restart();
    expect(t.text, '다시 켜도 남는 글.');
    expect(t.normalize, isFalse);
    expect(t.dict, 'EV=이브이');
    expect(t.rate, 1.4, reason: '0.1 단위로 맞춤');
    expect(t.pitch, 0.8);
    expect(t.gap, 0.5);
    expect(t.gender, 'M');
    expect(t.voiceFor('M'), 'ko-kr-x-kod-local');
    expect(t.voiceFor('F'), 'ko-kr-x-ism-local');
  });

  test('웹 페이지와 같은 이름으로 저장', () async {
    final s = await AppSettings.load();
    s.rate = 1.2;
    s.normalize = false;
    s.gender = 'M';
    final p = await SharedPreferences.getInstance();
    expect(p.getString('tts.rate'), '1.2');
    expect(p.getString('tts.norm'), '0');
    expect(p.getString('tts.g'), 'M');
  });

  test('이상한 값이 저장돼 있어도 범위 안으로', () async {
    SharedPreferences.setMockInitialValues({
      'tts.rate': '9',
      'tts.pitch': 'abc',
      'tts.gap': '-1',
      'tts.engine': 'azure',
    });
    final s = await AppSettings.load();
    expect(s.rate, AppSettings.maxRate);
    expect(s.pitch, 1.0);
    expect(s.gap, 0.0);
    expect(s.engine, EngineKind.device, reason: 'Azure는 아직 못 씀');
  });

  test('화면에 보일 값', () {
    expect(AppSettings.rateLabel(1.0), '1.0배');
    expect(AppSettings.pitchLabel(1.0), '보통');
    expect(AppSettings.pitchLabel(0.7), '낮게 0.7');
    expect(AppSettings.pitchLabel(1.3), '높게 1.3');
    expect(AppSettings.gapLabel(0), '없음');
    expect(AppSettings.gapLabel(0.5), '0.5초');
  });
}
