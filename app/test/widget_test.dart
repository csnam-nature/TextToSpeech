import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:read_aloud/app.dart';
import 'package:read_aloud/app_state.dart';
import 'package:read_aloud/engines/speech_engine.dart';
import 'package:read_aloud/reader/reader_controller.dart';
import 'package:read_aloud/settings/app_settings.dart';
import 'package:read_aloud/settings/key_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_engine.dart';

const text = '첫째 문장입니다. 둘째 문장입니다.\n셋째 문단입니다.';

Future<(FakeEngine, AppState)> pumpApp(
  WidgetTester tester, {
  double width = 400,
  double height = 800,
  String initial = text,
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({'tts.text': initial, ...prefs});
  final engine = FakeEngine(
    voices: [
      VoiceInfo({'name': 'ko-kr-x-ism-local', 'locale': 'ko-KR'}),
      VoiceInfo({
        'name': 'ko-kr-x-kod-network',
        'locale': 'ko-KR',
        'network_required': '1',
      }),
    ],
  );
  final settings = await AppSettings.load(keys: MemoryKeyStore());
  final app = AppState(settings: settings, reader: ReaderController(engine));
  await app.loadVoices();
  await tester.pumpWidget(ReadAloudApp(app: app));
  await tester.pumpAndSettle();
  return (engine, app);
}

/// 강조된(굵은) 글자를 꺼냅니다.
String? highlighted(WidgetTester tester, int i) {
  final t = tester.widget<Text>(find.byKey(Key('sentence-$i')));
  String? found;
  t.textSpan!.visitChildren((s) {
    if (s is TextSpan && s.style?.fontWeight == FontWeight.bold) {
      found = s.text;
    }
    return true;
  });
  return found;
}

void main() {
  testWidgets('휴대폰 너비: 글 입력 칸과 글자·문장 수, 설정은 따로 열림', (tester) async {
    // 갤럭시 S20 화면 너비(360)로 시험합니다.
    await pumpApp(tester, width: 360, height: 740);
    expect(find.byKey(const Key('text')), findsOneWidget);
    expect(find.text('29자 · 3문장'), findsOneWidget);
    expect(find.byKey(const Key('settingsPane')), findsNothing);

    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    expect(find.text('설정'), findsOneWidget);
    expect(find.byKey(const Key('rate')), findsOneWidget);
    expect(find.byKey(const Key('settingsDrawer')), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const Key('openLog')), 200);
    await tester.pumpAndSettle();
  });

  testWidgets('휴대폰 너비에서 읽는 중 화면이 넘치지 않음', (tester) async {
    final (engine, _) = await pumpApp(tester, width: 360, height: 740);
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    engine.sayWord('문장입니다');
    await tester.pump();
    expect(find.byKey(const Key('sentences')), findsOneWidget);
  });

  testWidgets('작은 태블릿 너비: 설정이 옆 서랍으로 열림', (tester) async {
    await pumpApp(tester, width: 700);
    expect(find.byKey(const Key('settingsPane')), findsNothing);
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settingsDrawer')), findsOneWidget);
    expect(find.byKey(const Key('rate')), findsOneWidget);
  });

  testWidgets('태블릿 가로 너비: 글과 설정이 나란히', (tester) async {
    await pumpApp(tester, width: 1100);
    expect(find.byKey(const Key('settingsPane')), findsOneWidget);
    expect(find.byKey(const Key('settings')), findsNothing);
    expect(find.byKey(const Key('text')), findsOneWidget);
    expect(find.byKey(const Key('rate')), findsOneWidget);
  });

  testWidgets('읽기를 누르면 문장을 강조하고, 일시정지·정지가 됨', (tester) async {
    final (engine, app) = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    expect(engine.spoken.single.trim(), '첫째 문장입니다.');
    expect(find.byKey(const Key('text')), findsNothing, reason: '읽는 동안은 문장 목록');
    expect(find.textContaining('문장 1 / 3 읽는 중'), findsOneWidget);

    engine.sayWord('문장입니다');
    await tester.pump();
    expect(highlighted(tester, 0), '문장입니다');

    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    expect(app.reader.state, ReaderState.paused);
    expect(find.text('이어 읽기'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sentence-2')));
    await tester.pump();
    expect(engine.spoken.last.trim(), '셋째 문단입니다.');

    await tester.tap(find.byKey(const Key('stop')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('text')),
      findsOneWidget,
      reason: '멈추면 다시 글 입력',
    );
  });

  testWidgets('숫자를 바꿔 읽어도 화면은 원문 숫자를 강조', (tester) async {
    final (engine, _) = await pumpApp(tester, initial: '요금은 15,000원입니다.');
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    expect(engine.spoken.single, contains('만 오천'));
    expect(find.textContaining('15,000원'), findsOneWidget, reason: '원문을 보여 줌');
    engine.sayWord('만 오천');
    await tester.pump();
    expect(highlighted(tester, 0), contains('15,000'));
  });

  testWidgets('입력한 글은 바로 저장됨', (tester) async {
    final (_, app) = await pumpApp(tester);
    await tester.enterText(find.byKey(const Key('text')), '새로 넣은 글. 두 번째.');
    await tester.pumpAndSettle();
    expect(app.settings.text, '새로 넣은 글. 두 번째.');
    final p = await SharedPreferences.getInstance();
    expect(p.getString('tts.text'), '새로 넣은 글. 두 번째.');
    expect(find.text('14자 · 2문장'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clear')));
    await tester.pumpAndSettle();
    expect(find.text('0자 · 0문장'), findsOneWidget);
    expect(p.getString('tts.text'), '');
  });

  testWidgets('설정: 속도·숫자 읽기·성별을 바꾸면 저장되고 적용됨', (tester) async {
    final (engine, app) = await pumpApp(tester, width: 1100, height: 1000);
    expect(find.byKey(const Key('voiceNote')), findsNothing);

    await tester.drag(find.byKey(const Key('rate')), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(app.settings.rate, greaterThan(1.0));
    expect(engine.speed, app.settings.rate);
    expect(find.text(AppSettings.rateLabel(app.settings.rate)), findsWidgets);

    await tester.tap(find.byKey(const Key('normalize')));
    await tester.pumpAndSettle();
    expect(app.settings.normalize, isFalse);
    expect(app.reader.normalizeOn, isFalse);

    await tester.tap(find.text('남성 · 1개 목소리'));
    await tester.pumpAndSettle();
    expect(app.settings.gender, 'M');
    expect(engine.voice?.name, 'ko-kr-x-kod-network');
    expect(
      find.byKey(const Key('voiceNote')),
      findsOneWidget,
      reason: '인터넷 필요 안내',
    );

    final p = await SharedPreferences.getInstance();
    expect(p.getString('tts.g'), 'M');
    expect(p.getString('tts.norm'), '0');
  });

  testWidgets('목소리를 고르면 그 성별의 목소리로 저장', (tester) async {
    final (engine, app) = await pumpApp(tester, width: 1100, height: 1000);
    expect(engine.voice?.name, 'ko-kr-x-ism-local');
    await tester.tap(find.byKey(const Key('voice')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('ko-kr-x-kod-network').last);
    await tester.pumpAndSettle();
    expect(app.settings.voiceFor('F'), 'ko-kr-x-kod-network');
    expect(engine.voice?.name, 'ko-kr-x-kod-network');
    expect(app.voiceChoice.isSubstitute, isTrue);
    expect(engine.pitch, closeTo(1.25, 1e-9), reason: '남성 목소리를 높여 대신 읽음');
  });

  testWidgets('읽기 사전: 낱말 추가·지우기, 글로 한꺼번에 고치기', (tester) async {
    final (_, app) = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dictionary')));
    await tester.pumpAndSettle();
    expect(find.text('OCPP'), findsOneWidget);
    expect(find.text('→ 오씨피피'), findsOneWidget);

    await tester.tap(find.byKey(const Key('addEntry')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('entryWord')), 'EV');
    await tester.enterText(find.byKey(const Key('entryReading')), '이브이');
    await tester.tap(find.byKey(const Key('saveEntry')));
    await tester.pumpAndSettle();
    expect(app.settings.dict, endsWith('EV=이브이'));
    expect(find.text('→ 이브이'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete-0')));
    await tester.pumpAndSettle();
    expect(app.settings.dict, isNot(contains('OCPP')));

    await tester.tap(find.byKey(const Key('dictRawToggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dictRaw')), 'QR=큐 알');
    await tester.tap(find.byKey(const Key('saveDictRaw')));
    await tester.pumpAndSettle();
    expect(app.settings.dict, 'QR=큐 알');
    expect(app.reader.dict, 'QR=큐 알');
    expect(find.text('→ 큐 알'), findsOneWidget);
  });

  testWidgets('읽는 대로 보기: 바뀐 문장을 보여 줌', (tester) async {
    await pumpApp(tester, initial: '요금은 15,000원입니다. 고맙습니다.');
    await tester.tap(find.byKey(const Key('preview')));
    await tester.pumpAndSettle();
    expect(find.text('바뀐 문장 1개 / 전체 2개'), findsOneWidget);
    expect(find.textContaining('만 오천'), findsOneWidget);
  });
}
