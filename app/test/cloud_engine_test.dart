import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:read_aloud/engines/cloud_engine.dart';
import 'package:read_aloud/engines/gemini_client.dart';
import 'package:read_aloud/engines/speech_engine.dart';

import 'fake_engine.dart';

String geminiReply(List<int> pcm) => jsonEncode({
  'candidates': [
    {
      'content': {
        'parts': [
          {
            'inlineData': {
              'mimeType': 'audio/L16;rate=24000',
              'data': base64Encode(pcm),
            },
          },
        ],
      },
    },
  ],
});

void main() {
  test('Azure: 키가 없으면 받지 않고 안내', () async {
    var calls = 0;
    final e = AzureEngine(
      FakeOut(),
      client: MockClient((r) async {
        calls++;
        return http.Response('', 200);
      }),
    );
    expect(await e.speak('가'), SpeakEnd.error);
    expect(e.lastError, contains('Azure 키를 넣어 주세요'));
    expect(calls, 0);
  });

  test('Azure: 받은 MP3를 재생 속도 1로, 같은 글은 다시 받지 않음', () async {
    final bodies = <String>[];
    final out = FakeOut();
    final e = AzureEngine(
      out,
      client: MockClient((r) async {
        bodies.add(r.body);
        return http.Response.bytes(utf8.encode(r.body.length.toString()), 200);
      }),
    )..key = 'k';
    await e.setSpeed(1.3);
    await e.setVoice(AzureEngineVoices.injoon);
    expect(await e.speak('하나'), SpeakEnd.completed);
    expect(await e.speak('하나'), SpeakEnd.completed);
    expect(bodies, hasLength(1));
    expect(bodies.single, contains("voice name='ko-KR-InJoonNeural'"));
    expect(bodies.single, contains("rate='+30%'"));
    expect(out.played.map((p) => p.$2), ['audio/mpeg', 'audio/mpeg']);
    expect(out.played.map((p) => p.$3), [1.0, 1.0]);
    // 속도를 바꾸면 새로 받음.
    await e.setSpeed(1.0);
    await e.speak('하나');
    expect(bodies, hasLength(2));
  });

  test('다음 글을 미리 받아 둠', () async {
    final asked = <String>[];
    final e = AzureEngine(
      FakeOut(),
      client: MockClient((r) async {
        asked.add(RegExp(r'>([^<>]*)</prosody').firstMatch(r.body)![1]!);
        return http.Response.bytes([1], 200);
      }),
    )..key = 'k';
    e.prepareNext('둘');
    await e.speak('하나');
    await pumpEventQueue();
    expect(asked, ['하나', '둘']);
    await e.speak('둘');
    expect(asked, ['하나', '둘'], reason: '이미 받아 둔 글');
  });

  test('실패한 음성은 보관하지 않고 다음에 다시 받음', () async {
    var fail = true;
    var calls = 0;
    final e = AzureEngine(
      FakeOut(),
      client: MockClient((r) async {
        calls++;
        return fail ? http.Response('', 401) : http.Response.bytes([1], 200);
      }),
    )..key = 'k';
    expect(await e.speak('가'), SpeakEnd.error);
    expect(e.lastError, contains('키나 지역'));
    fail = false;
    expect(await e.speak('가'), SpeakEnd.completed);
    expect(e.lastError, isNull);
    expect(calls, greaterThan(2));
  });

  test('보관 수를 넘으면 오래된 것부터 지움', () async {
    final e = AzureEngine(
      FakeOut(),
      client: MockClient((r) async => http.Response.bytes([1], 200)),
    )..key = 'k';
    for (var i = 0; i < 45; i++) {
      await e.speak('문장 $i');
    }
    expect(e.cached, 40);
  });

  test('받는 중에 멈추면 취소, 재생 중에 멈추면 취소', () async {
    final gate = Completer<void>();
    final out = FakeOut(autoEnd: false);
    final e = AzureEngine(
      out,
      client: MockClient((r) async {
        await gate.future;
        return http.Response.bytes([1], 200);
      }),
    )..key = 'k';
    final fetching = <bool>[];
    e.onFetching = fetching.add;
    final f = e.speak('가');
    await pumpEventQueue();
    await e.stop();
    gate.complete();
    expect(await f, SpeakEnd.cancelled);
    expect(out.played, isEmpty);
    expect(fetching.first, isTrue);
    expect(fetching.last, isFalse);

    final g = e.speak('가');
    await pumpEventQueue();
    expect(out.played, hasLength(1));
    await e.stop();
    expect(await g, SpeakEnd.cancelled);
  });

  test('Gemini: WAV를 재생 속도로, 다른 엔진 목소리면 성별 기본 목소리', () async {
    final bodies = <Map>[];
    final out = FakeOut();
    final e =
        GeminiEngine(
            out,
            client: MockClient((r) async {
              bodies.add(jsonDecode(r.body) as Map);
              return http.Response(geminiReply([0, 0, 1, 1]), 200);
            }),
          )
          ..key = 'g'
          ..style = '차분하게';
    expect(e.groupChars, 300);
    await e.setSpeed(1.2);
    await e.setVoice(AzureEngineVoices.injoon);
    expect(await e.speak('하나'), SpeakEnd.completed);
    final cfg = jsonEncode(bodies.single['generationConfig']);
    expect(cfg, contains('"voice":"Charon"'));
    expect(jsonEncode(bodies.single['contents']), contains('차분하게'));
    expect(out.played.single.$2, 'audio/wav');
    expect(out.played.single.$3, 1.2);
    expect(out.played.single.$1.length, 44 + 4);

    await e.setVoice(GeminiClient.voices.firstWhere((v) => v.name == 'Leda'));
    await e.speak('하나');
    expect(
      jsonEncode(bodies.last['generationConfig']),
      contains('"voice":"Leda"'),
    );
  });

  test('Gemini: 한도 오류 안내', () async {
    final e = GeminiEngine(
      FakeOut(),
      client: MockClient((r) async => http.Response('{}', 429)),
    )..key = 'g';
    expect(await e.speak('가'), SpeakEnd.error);
    expect(e.lastError, contains('요청 한도'));
  });
}

/// 시험에 쓰는 Azure 목소리.
class AzureEngineVoices {
  static final injoon = VoiceInfo({
    'name': 'ko-KR-InJoonNeural',
    'locale': 'ko-KR',
    'gender': 'male',
  });
}
