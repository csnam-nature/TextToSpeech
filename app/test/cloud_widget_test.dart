import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:read_aloud/app.dart';
import 'package:read_aloud/app_state.dart';
import 'package:read_aloud/engines/cloud_engine.dart';
import 'package:read_aloud/engines/engine_switch.dart';
import 'package:read_aloud/reader/reader_controller.dart';
import 'package:read_aloud/settings/app_settings.dart';
import 'package:read_aloud/settings/key_store.dart';
import 'package:read_aloud/ui/key_help.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_engine.dart';

const text = '첫째 문장입니다. 둘째 문장입니다. 셋째 문장입니다.\n\n넷째 문단입니다.';

String geminiReply() => jsonEncode({
  'candidates': [
    {
      'content': {
        'parts': [
          {
            'inlineData': {
              'mimeType': 'audio/L16;rate=24000',
              'data': base64Encode([0, 0]),
            },
          },
        ],
      },
    },
  ],
});

class Rig {
  Rig(this.app, this.out, this.keys, this.requests);
  final AppState app;
  final FakeOut out;
  final MemoryKeyStore keys;
  final List<http.Request> requests;
  int status = 200;
}

Future<Rig> pumpRig(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({'tts.text': text});
  final requests = <http.Request>[];
  late Rig rig;
  final client = MockClient((r) async {
    requests.add(r);
    if (rig.status != 200) return http.Response('{}', rig.status);
    if (r.url.host.contains('googleapis')) {
      return http.Response(geminiReply(), 200);
    }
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
    return http.Response.bytes([1], 200);
  });
  final out = FakeOut(autoEnd: false);
  final sw = EngineSwitch({
    'device': FakeEngine(),
    'azure': AzureEngine(out, client: client),
    'gemini': GeminiEngine(out, client: client),
  }, initial: 'device');
  final keys = MemoryKeyStore();
  final settings = await AppSettings.load(keys: keys);
  final app = AppState(settings: settings, reader: ReaderController(sw));
  await app.loadVoices();
  rig = Rig(app, out, keys, requests);
  await tester.pumpWidget(ReadAloudApp(app: app));
  await tester.pumpAndSettle();
  return rig;
}

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('settings')));
  await tester.pumpAndSettle();
}

Future<void> show(WidgetTester tester, Key key, {double step = 120}) async {
  await tester.scrollUntilVisible(
    find.byKey(key),
    step,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Azure: 키·지역을 넣고 연결 확인하면 목소리 목록이 바뀜', (tester) async {
    final rig = await pumpRig(tester);
    await openSettings(tester);
    expect(find.byKey(const Key('azKey')), findsNothing);

    await tester.tap(find.text('Azure'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('azRegion')), findsOneWidget);
    expect(find.text('koreacentral'), findsOneWidget);
    expect(find.byKey(const Key('engineNote')), findsOneWidget);
    expect(find.textContaining('Azure 키를 넣어 주세요'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('azKey')), 'my-azure-key');
    await tester.pumpAndSettle();
    expect(rig.keys.values[AppSettings.azKeyName], 'my-azure-key');
    // 키는 가려서 보임.
    final field = tester.widget<TextField>(find.byKey(const Key('azKey')));
    expect(field.obscureText, isTrue);

    await tester.tap(find.byKey(const Key('connect')));
    await tester.pumpAndSettle();
    expect(
      find.text('연결됐어요. 한국어 목소리 2개(여성 1, 남성 1)를 쓸 수 있어요.'),
      findsOneWidget,
    );
    expect(
      rig.requests.last.headers['Ocp-Apim-Subscription-Key'],
      'my-azure-key',
    );
    await show(tester, const Key('voice'));
    expect(find.textContaining('선히 SunHi'), findsOneWidget);
    expect(find.byKey(const Key('reloadVoices')), findsNothing);

    await show(tester, const Key('clearKey'), step: -120);
    await tester.tap(find.byKey(const Key('clearKey')));
    await tester.pumpAndSettle();
    expect(rig.keys.values.containsKey(AppSettings.azKeyName), isFalse);
  });

  testWidgets('Gemini: 모델·말투 고르기, 음높이는 조절 안 됨', (tester) async {
    final rig = await pumpRig(tester);
    await openSettings(tester);
    await tester.tap(find.text('Gemini'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gmModel')), findsOneWidget);
    expect(find.text('아나운서 (뉴스)'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('gmKey')), 'g-key');

    await tester.tap(find.byKey(const Key('gmStyle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('직접 입력').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('gmCustom')), '천천히 또박또박');
    await tester.pumpAndSettle();
    expect(rig.app.settings.gmStyleText, '천천히 또박또박');

    await show(tester, const Key('pitch'));
    expect(find.text('Gemini는 조절 안 됨'), findsOneWidget);
    expect(
      tester.widget<Slider>(find.byKey(const Key('pitch'))).onChanged,
      isNull,
    );
  });

  testWidgets('Gemini로 읽으면 같은 문단 문장을 묶어 함께 표시', (tester) async {
    final rig = await pumpRig(tester);
    rig.app.settings.engine = EngineKind.gemini;
    rig.app.settings.gmKey = 'g';
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('play')));
    await tester.pumpAndSettle();
    expect(rig.out.played, hasLength(1));
    expect(find.text('문장 1~3 / 4 읽는 중 · 문장을 누르면 거기부터 읽어요'), findsOneWidget);
    Color? bg(int i) => tester
        .widget<Material>(
          find
              .ancestor(
                of: find.byKey(Key('sentence-$i')),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;
    expect(bg(0), bg(2));
    expect(bg(2), isNot(bg(3)));
    // 첫 묶음을 받은 뒤 다음 문단도 미리 받아 둠.
    final asked = [
      for (final r in rig.requests) jsonEncode(jsonDecode(r.body)['contents']),
    ];
    expect(asked.last, contains('넷째 문단입니다.'));

    rig.out.end();
    await tester.pumpAndSettle();
    expect(find.text('문장 4 / 4 읽는 중 · 문장을 누르면 거기부터 읽어요'), findsOneWidget);
    expect(rig.requests, hasLength(2), reason: '넷째 문단은 이미 받아 둠');
    rig.out.end();
    await tester.pumpAndSettle();
    expect(rig.app.reader.state, ReaderState.idle);
  });

  testWidgets('키가 틀리면 읽기를 멈추고 이유를 보여 줌', (tester) async {
    final rig = await pumpRig(tester);
    rig.app.settings.engine = EngineKind.azure;
    rig.app.settings.azKey = 'wrong';
    rig.status = 401;
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    await tester.pumpAndSettle();
    expect(rig.app.reader.state, ReaderState.paused);
    expect(find.byKey(const Key('readError')), findsOneWidget);
    expect(find.textContaining('Azure 키나 지역이 맞지 않아요'), findsOneWidget);
    expect(find.textContaining('문장 1부터 다시 읽어요'), findsOneWidget);

    rig.status = 200;
    await tester.tap(find.byKey(const Key('play')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('readError')), findsNothing);
    expect(rig.out.played, hasLength(1));
    await rig.app.reader.stop();
    await tester.pumpAndSettle();
  });

  for (final engine in ['Azure', 'Gemini']) {
    testWidgets('$engine: 키 만드는 법 팝업', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await pumpRig(tester);
      await openSettings(tester);
      await tester.tap(find.text(engine));
      await tester.pumpAndSettle();
      expect(find.textContaining('"키 만드는 법"을 누르면'), findsOneWidget);
      expect(find.textContaining('README'), findsNothing);

      await show(tester, const Key('keyHelp'));
      await tester.tap(find.byKey(const Key('keyHelp')));
      await tester.pumpAndSettle();
      final help = engine == 'Azure' ? KeyHelp.azure : KeyHelp.gemini;
      expect(find.byKey(const Key('keyHelpDialog')), findsOneWidget);
      expect(find.text(help.title), findsOneWidget);
      expect(find.text(help.steps.first), findsOneWidget);

      await tester.tap(find.byKey(const Key('copyKeyHelpUrl')));
      await tester.pumpAndSettle();
      expect(copied, help.url);
      expect(find.textContaining('주소를 복사했어요'), findsOneWidget);

      await tester.tap(find.byKey(const Key('closeKeyHelp')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('keyHelpDialog')), findsNothing);
    });
  }

  testWidgets('키 만드는 법 팝업은 큰 글씨·작은 화면에서도 넘치지 않음', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2),
          ),
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showKeyHelp(context, EngineKind.azure),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('keyHelpDialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
