import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:read_aloud/app_state.dart';
import 'package:read_aloud/engines/cloud_engine.dart';
import 'package:read_aloud/engines/engine_switch.dart';
import 'package:read_aloud/engines/speech_engine.dart';
import 'package:read_aloud/reader/reader_controller.dart';
import 'package:read_aloud/settings/app_settings.dart';
import 'package:read_aloud/settings/key_store.dart';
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
    final e = FakeEngine(
      voices: [
        VoiceInfo({'name': 'ko-kr-x-ism-local', 'locale': 'ko-KR'}),
      ],
    );
    final s = await AppSettings.load(keys: MemoryKeyStore());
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

  test('엔진을 바꾸면 그 엔진의 목소리·키·말투로 읽음', () async {
    final device = FakeEngine(
      autoComplete: true,
      voices: [
        VoiceInfo({'name': 'ko-kr-x-ism-local', 'locale': 'ko-KR'}),
      ],
    );
    final requests = <http.Request>[];
    final client = MockClient((r) async {
      requests.add(r);
      if (r.url.path.endsWith('voices/list')) {
        return http.Response(
          jsonEncode([
            {
              'ShortName': 'ko-KR-SunHiNeural',
              'LocalName': '선히',
              'Gender': 'Female',
              'Locale': 'ko-KR',
            },
            {
              'ShortName': 'ko-KR-JiMinNeural',
              'LocalName': '지민',
              'Gender': 'Female',
              'Locale': 'ko-KR',
            },
            {
              'ShortName': 'ko-KR-InJoonNeural',
              'LocalName': '인준',
              'Gender': 'Male',
              'Locale': 'ko-KR',
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response.bytes([1, 2], 200);
    });
    final azure = AzureEngine(FakeOut(), client: client);
    final gemini = GeminiEngine(FakeOut(), client: client);
    final sw = EngineSwitch({
      'device': device,
      'azure': azure,
      'gemini': gemini,
    }, initial: 'device');
    final keys = MemoryKeyStore();
    final s = await AppSettings.load(keys: keys);
    final app = AppState(settings: s, reader: ReaderController(sw));
    await app.loadVoices();
    await settle();
    expect(app.voices.single.name, 'ko-kr-x-ism-local');
    expect(app.engineNote, isNull);

    s.engine = EngineKind.azure;
    await settle();
    expect(sw.id, 'azure');
    expect(app.voices.map((v) => v.name), [
      'ko-KR-SunHiNeural',
      'ko-KR-InJoonNeural',
      'ko-KR-HyunsuMultilingualNeural',
    ]);
    expect(app.engineNote!.warn, isTrue);
    expect(app.engineNote!.text, contains('Azure 키를 넣어 주세요'));

    // 키 없이 읽으면 멈추고 안내.
    await app.reader.play();
    await settle();
    expect(app.reader.state, ReaderState.paused);
    expect(app.reader.errorText, contains('Azure 키'));
    await app.reader.stop();

    s.azKey = 'k';
    await settle();
    expect(azure.key, 'k');
    expect(app.engineNote!.text, contains('연결 확인을 누르면'));
    await app.connect();
    await settle();
    expect(app.connectNote!.text, '연결됐어요. 한국어 목소리 3개(여성 2, 남성 1)를 쓸 수 있어요.');
    expect(app.voices.map((v) => v.name), contains('ko-KR-JiMinNeural'));
    expect(app.engineNote!.text, contains('신경망'));

    app.chooseVoice(
      app.voices.firstWhere((v) => v.name == 'ko-KR-JiMinNeural'),
    );
    await settle();
    expect(azure.voice?.name, 'ko-KR-JiMinNeural');
    expect(s.voiceFor('F'), 'ko-KR-JiMinNeural');

    s.engine = EngineKind.gemini;
    s.gmKey = 'g';
    s.gmStyle = 'pt';
    await settle();
    expect(sw.id, 'gemini');
    expect(app.voices, hasLength(30));
    expect(gemini.voice?.name, 'Kore');
    expect(gemini.style, startsWith('A confident business presenter'));
    expect(app.connectNote, isNull, reason: 'Azure 결과는 Gemini에서 안 보임');

    s.engine = EngineKind.device;
    await settle();
    expect(device.voice?.name, 'ko-kr-x-ism-local');
    expect(
      keys.values.keys,
      containsAll([AppSettings.azKeyName, AppSettings.gmKeyName]),
    );
  });

  test('연결 확인이 실패하면 이유를 보여 줌', () async {
    final client = MockClient((r) async => http.Response('', 401));
    final sw = EngineSwitch({
      'device': FakeEngine(),
      'azure': AzureEngine(FakeOut(), client: client),
      'gemini': GeminiEngine(FakeOut(), client: client),
    }, initial: 'device');
    final s = await AppSettings.load(keys: MemoryKeyStore());
    final app = AppState(settings: s, reader: ReaderController(sw));
    s.engine = EngineKind.gemini;
    s.gmKey = 'wrong';
    await settle();
    await app.connect();
    expect(app.connectNote!.warn, isTrue);
    expect(app.connectNote!.text, contains('Gemini API 키가 맞지 않아요'));
  });
}
