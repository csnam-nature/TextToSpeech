import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ko_text/ko_text.dart';
import 'package:read_aloud/engines/azure_client.dart';
import 'package:read_aloud/engines/cloud_error.dart';
import 'package:read_aloud/engines/gemini_client.dart';

Matcher kind(String k) => isA<CloudError>().having((e) => e.kind, 'kind', k);

void main() {
  group('Azure', () {
    test('SSML: 속도·음높이·쉼·특수 문자', () {
      final x = AzureClient.ssml(
        'A&B <쉼>$pauseMark끝$longPauseMark',
        'ko-KR-SunHiNeural',
        1.2,
        0.8,
      );
      expect(
        x,
        "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='ko-KR'>"
        "<voice name='ko-KR-SunHiNeural'><prosody rate='+20%' pitch='-10%'>"
        "A&amp;B &lt;쉼&gt;<break time='400ms'/>끝<break time='1000ms'/>"
        '</prosody></voice></speak>',
      );
      expect(
        AzureClient.ssml('a', 'v', 1, 1),
        contains("rate='+0%' pitch='+0%'"),
      );
    });

    test('음성 요청: 주소·머리말·본문', () async {
      late http.Request seen;
      final c = AzureClient(
        MockClient((r) async {
          seen = r;
          return http.Response.bytes([1, 2, 3], 200);
        }),
      );
      final b = await c.synth(
        region: ' KoreaCentral ',
        key: 'k1',
        voice: 'ko-KR-InJoonNeural',
        text: '안녕',
        rate: 0.8,
      );
      expect(b, [1, 2, 3]);
      expect(seen.method, 'POST');
      expect(
        seen.url.toString(),
        'https://koreacentral.tts.speech.microsoft.com/cognitiveservices/v1',
      );
      expect(seen.headers['Ocp-Apim-Subscription-Key'], 'k1');
      expect(
        seen.headers['X-Microsoft-OutputFormat'],
        'audio-24khz-48kbitrate-mono-mp3',
      );
      expect(seen.headers['Content-Type'], startsWith('application/ssml+xml'));
      expect(seen.body, contains("rate='-20%'"));
      expect(seen.body, contains('>안녕<'));
    });

    test('401이면 토큰을 받아 한 번 더, 토큰은 다시 씀', () async {
      final calls = <String>[];
      final c = AzureClient(
        MockClient((r) async {
          calls.add(
            '${r.url.host}${r.url.path} ${r.headers['Authorization'] ?? 'key'}',
          );
          if (r.url.path.endsWith('issueToken')) return http.Response('T', 200);
          if (r.headers['Authorization'] == 'Bearer T') {
            return http.Response.bytes([9], 200);
          }
          return http.Response('', 401);
        }),
      );
      await c.synth(region: 'koreacentral', key: 'k', voice: 'v', text: 'a');
      await c.synth(region: 'koreacentral', key: 'k', voice: 'v', text: 'b');
      expect(calls, [
        'koreacentral.tts.speech.microsoft.com/cognitiveservices/v1 key',
        'koreacentral.api.cognitive.microsoft.com/sts/v1.0/issueToken key',
        'koreacentral.tts.speech.microsoft.com/cognitiveservices/v1 Bearer T',
        'koreacentral.tts.speech.microsoft.com/cognitiveservices/v1 key',
        'koreacentral.tts.speech.microsoft.com/cognitiveservices/v1 Bearer T',
      ]);
    });

    test('목소리 목록: 한국어만, 성별·이름', () async {
      final c = AzureClient(
        MockClient(
          (r) async => http.Response(
            jsonEncode([
              {
                'ShortName': 'ko-KR-SunHiNeural',
                'LocalName': '선히',
                'Gender': 'Female',
                'Locale': 'ko-KR',
              },
              {
                'ShortName': 'en-US-AvaNeural',
                'LocalName': 'Ava',
                'Gender': 'Female',
                'Locale': 'en-US',
              },
              {
                'ShortName': 'ko-KR-BongJinNeural',
                'LocalName': '봉진',
                'Gender': 'Male',
                'Locale': 'ko-KR',
              },
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final list = await c.listVoices('koreacentral', 'k');
      expect(list.map((v) => v.name), [
        'ko-KR-SunHiNeural',
        'ko-KR-BongJinNeural',
      ]);
      expect(list.map((v) => v.gender), ['F', 'M']);
      expect(list.first.label, '선히 SunHi (여성)');
    });

    test('오류 종류와 안내', () async {
      Future<void> expectKind(int status, String k) async {
        final c = AzureClient(
          MockClient((r) async => http.Response('', status)),
        );
        await expectLater(
          c.synth(region: 'r', key: 'k', voice: 'v', text: 't'),
          throwsA(kind(k)),
        );
      }

      await expectKind(403, 'auth');
      await expectKind(429, 'limit');
      await expectKind(400, 'bad');
      await expectKind(500, 'http');
      final down = AzureClient(
        MockClient((r) async => throw http.ClientException('끊김')),
      );
      await expectLater(
        down.synth(region: 'r', key: 'k', voice: 'v', text: 't'),
        throwsA(kind('network')),
      );
      expect(AzureClient.message(const CloudError('auth')), contains('키나 지역'));
      expect(AzureClient.message(const CloudError('limit')), contains('한도'));
      expect(AzureClient.message(const CloudError('network')), contains('인터넷'));
      expect(
        AzureClient.message(const CloudError('http', status: 503)),
        contains('503'),
      );
    });
  });

  group('Gemini', () {
    test('새 모델 본문: 쉼 태그, 말투는 speech_metadata', () {
      final b = GeminiClient.body(
        model: 'gemini-3.8-flash-tts',
        voice: 'Kore',
        text: '하나$pauseMark둘$longPauseMark셋',
        style: ' 차분하게 ',
      );
      expect(
        jsonEncode(b),
        jsonEncode({
          'contents': [
            {
              'role': 'user',
              'parts': [
                {
                  'text': '하나 <short pause> 둘 <long pause> 셋',
                  'speech_metadata': {'style': '차분하게'},
                },
              ],
            },
          ],
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
              'voiceConfig': {'voice': 'Kore'},
            },
          },
        }),
      );
    });

    test('2.5 모델 본문: 쉼표·말줄임표, 말투는 앞 지시문', () {
      final b = GeminiClient.body(
        model: 'gemini-2.5-flash-preview-tts',
        voice: 'Charon',
        text: '하나 $pauseMark 둘$longPauseMark셋',
        style: 'calm',
      );
      final part = ((b['contents'] as List).first as Map)['parts'][0] as Map;
      expect(
        part['text'],
        'Read the following Korean text aloud in this style: calm\nText: 하나, 둘… 셋',
      );
      expect(part.containsKey('speech_metadata'), isFalse);
      expect(
        jsonEncode(b['generationConfig']),
        contains('"prebuiltVoiceConfig":{"voiceName":"Charon"}'),
      );
      final plain = GeminiClient.body(
        model: 'gemini-2.5-flash-preview-tts',
        voice: 'Charon',
        text: '가',
      );
      expect(
        (((plain['contents'] as List).first as Map)['parts'][0] as Map)['text'],
        '가',
      );
    });

    test('말투 지시문 고르기', () {
      expect(
        GeminiClient.styleText('anchor', ''),
        startsWith('A professional Korean TV news anchor'),
      );
      expect(GeminiClient.styleText('none', 'x'), '');
      expect(GeminiClient.styleText('custom', '  천천히  '), '천천히');
      expect(GeminiClient.voices, hasLength(30));
      expect(GeminiClient.voices.where((v) => v.gender == 'F'), hasLength(14));
      expect(GeminiClient.voices.first.label, 'Kore (여성, 단단한)');
    });

    test('PCM 응답에 WAV 머리말을 붙임', () {
      final pcm = Uint8List.fromList(List.generate(8, (i) => i));
      final w = GeminiClient.audioBytes({
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'inlineData': {
                    'mimeType': 'audio/L16;codec=pcm;rate=16000',
                    'data': base64Encode(pcm),
                  },
                },
              ],
            },
          },
        ],
      });
      expect(w.length, 44 + 8);
      expect(ascii.decode(w.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(w.sublist(8, 16)), 'WAVEfmt ');
      final v = ByteData.sublistView(w);
      expect(v.getUint32(24, Endian.little), 16000);
      expect(v.getUint32(28, Endian.little), 32000);
      expect(v.getUint32(40, Endian.little), 8);
      expect(w.sublist(44), pcm);
    });

    test('WAV 응답은 그대로, 음성이 없으면 empty', () {
      final wav = GeminiClient.wavFromPcm16([0, 0], 24000);
      expect(
        GeminiClient.audioBytes({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'inline_data': {
                      'mime_type': 'audio/wav',
                      'data': base64Encode(wav),
                    },
                  },
                ],
              },
            },
          ],
        }),
        wav,
      );
      expect(
        () => GeminiClient.audioBytes({
          'candidates': [
            {'finishReason': 'SAFETY'},
          ],
        }),
        throwsA(
          isA<CloudError>()
              .having((e) => e.kind, 'kind', 'empty')
              .having((e) => e.detail, 'detail', 'SAFETY'),
        ),
      );
    });

    test('요청 주소·머리말과 오류 종류', () async {
      late http.Request seen;
      final ok = GeminiClient(
        MockClient((r) async {
          seen = r;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'inlineData': {
                          'mimeType': 'audio/wav',
                          'data': base64Encode(
                            GeminiClient.wavFromPcm16([1, 2], 24000),
                          ),
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      await ok.test(key: 'g1', model: 'gemini-3.8-flash-lite-tts');
      expect(
        seen.url.toString(),
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash-lite-tts:generateContent',
      );
      expect(seen.headers['x-goog-api-key'], 'g1');
      expect(seen.body, contains('연결 확인'));

      Future<void> expectKind(int status, String k, [String msg = '']) async {
        final c = GeminiClient(
          MockClient(
            (r) async => http.Response(
              jsonEncode({
                'error': {'message': msg},
              }),
              status,
            ),
          ),
        );
        await expectLater(
          c.synth(key: 'k', model: 'x', voice: 'Kore', text: 't'),
          throwsA(kind(k)),
        );
      }

      await expectKind(
        400,
        'auth',
        'API key not valid. Please pass a valid API key.',
      );
      await expectKind(403, 'denied');
      await expectKind(429, 'limit');
      await expectKind(404, 'model');
      await expectKind(400, 'bad');
      await expectKind(500, 'http');
      final down = GeminiClient(
        MockClient((r) async => throw http.ClientException('끊김')),
      );
      await expectLater(
        down.synth(key: 'k', model: 'x', voice: 'Kore', text: 't'),
        throwsA(kind('network')),
      );
      await expectLater(
        ok.synth(key: 'k', model: 'x', voice: 'ko-KR-SunHiNeural', text: 't'),
        throwsA(kind('voice')),
      );
      expect(
        GeminiClient.message(const CloudError('auth')),
        contains('AI Studio'),
      );
      expect(GeminiClient.message(const CloudError('limit')), contains('한도'));
      expect(
        GeminiClient.message(const CloudError('empty', detail: 'SAFETY')),
        contains('(SAFETY)'),
      );
    });
  });
}
