import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:read_aloud/main.dart';
import 'package:read_aloud/probe/reader_controller.dart';
import 'package:read_aloud/probe/speech_engine.dart';

import 'fake_engine.dart';

void main() {
  const text = '첫째 문장입니다. 둘째 문장입니다.\n셋째 문단입니다.';

  Future<(FakeEngine, ReaderController)> pumpApp(WidgetTester tester) async {
    final engine = FakeEngine(voices: [
      VoiceInfo({'name': 'ko-kr-x-ism-local', 'locale': 'ko-KR'}),
      VoiceInfo({'name': 'ko-kr-x-kod-network', 'locale': 'ko-KR', 'network_required': '1'}),
    ]);
    final reader = ReaderController(engine);
    await reader.setText(text);
    await tester.pumpWidget(ReadAloudApp(reader: reader, initialText: text));
    await tester.pumpAndSettle();
    return (engine, reader);
  }

  testWidgets('문장 목록과 목소리 수를 보여 줌', (tester) async {
    await pumpApp(tester);
    expect(find.text('읽기 시험 (3단계)'), findsOneWidget);
    expect(find.text('한국어 목소리 2개 (여성 1, 남성 1)'), findsOneWidget);
    expect(find.byKey(const Key('sentence-0')), findsOneWidget);
    expect(find.byKey(const Key('sentence-2')), findsOneWidget);
  });

  testWidgets('읽기를 누르면 첫 문장을 읽고 상태가 바뀜', (tester) async {
    final (engine, reader) = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    expect(engine.spoken.single.trim(), '첫째 문장입니다.');
    expect(find.textContaining('읽는 중 · 문장 1/3'), findsOneWidget);

    engine.sayWord('문장입니다');
    await tester.pump();
    expect(find.textContaining('단어 알림 1회'), findsOneWidget);

    await tester.tap(find.byKey(const Key('play'))); // 일시정지
    await tester.pump();
    expect(reader.state, ReaderState.paused);
    expect(find.textContaining('일시정지 · 문장 1/3'), findsOneWidget);
  });

  testWidgets('문장을 누르면 그 문장부터 읽음', (tester) async {
    final (engine, _) = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('sentence-2')));
    await tester.pump();
    expect(engine.spoken.single.trim(), '셋째 문단입니다.');
  });

  testWidgets('넓은 화면(태블릿 가로)에서도 넘침 없이 그려짐', (tester) async {
    tester.view.physicalSize = const Size(2048, 1536);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('좁은 화면(작은 휴대폰)에서도 넘침 없이 그려짐', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('숫자 시험 글을 넣으면 읽는 대로 바꾼 문장을 보여 주고, 읽는 대로 보기에 바뀐 문장이 나옴', (tester) async {
    final (_, reader) = await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.article_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('숫자 시험 글 넣기'));
    await tester.pumpAndSettle();
    expect(reader.sentences.length, greaterThan(5));
    expect(find.textContaining('만 오천 원'), findsWidgets);

    await tester.tap(find.byKey(const Key('preview')));
    await tester.pumpAndSettle();
    expect(find.text('바뀐 문장 9개 / 전체 9개'), findsOneWidget);
    expect(find.textContaining('→ '), findsWidgets);
  });

  testWidgets('숫자 읽기 스위치를 끄면 원문 그대로 보여 줌', (tester) async {
    final (_, reader) = await pumpApp(tester);
    await reader.setText('요금은 15,000원입니다.');
    await tester.pumpAndSettle();
    expect(find.textContaining('만 오천 원'), findsWidgets);
    await tester.tap(find.byKey(const Key('normalize')));
    await tester.pumpAndSettle();
    expect(reader.normalizeOn, isFalse);
    expect(find.textContaining('15,000원'), findsWidgets);
  });
}
