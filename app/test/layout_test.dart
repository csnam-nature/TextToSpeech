import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:read_aloud/engines/speech_engine.dart';
import 'package:read_aloud/reader/reader_controller.dart';
import 'package:read_aloud/reader/sample_text.dart';
import 'package:read_aloud/settings/app_settings.dart';

import 'widget_test.dart' show pumpApp;

/// 휴대폰·태블릿 × 세로·가로 (갤럭시 S20, 10인치 태블릿 기준, 상태 표시줄 뺀 크기).
const sizes = {
  '휴대폰 세로': Size(360, 740),
  '휴대폰 가로': Size(740, 336),
  '태블릿 세로': Size(800, 1220),
  '태블릿 가로': Size(1280, 752),
};

void main() {
  for (final MapEntry(key: name, value: size) in sizes.entries) {
    for (final big in [false, true]) {
      final label = big ? '$name, 글자 아주 크게 + 휴대폰 글자 1.3배' : name;
      testWidgets('$label: 쓰기·읽기·오류·설정 화면이 넘치지 않음', (tester) async {
        if (big) {
          tester.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        final (engine, app) = await pumpApp(
          tester,
          width: size.width,
          height: size.height,
          initial: sampleText,
          prefs: {
            'tts.theme': big ? 'dark' : 'light',
            'tts.textSize': big ? '1.5' : '1.0',
          },
        );
        expect(find.byKey(const Key('text')), findsOneWidget);

        // 읽는 중
        await tester.tap(find.byKey(const Key('play')));
        await tester.pump();
        engine.sayWord('문장');
        await tester.pump();
        expect(find.byKey(const Key('sentences')), findsOneWidget);

        // 오류로 멈춤: 빨간 안내 상자
        engine.finish(SpeakEnd.error);
        await tester.pumpAndSettle();
        expect(app.reader.state, ReaderState.paused);
        expect(find.byKey(const Key('readError')), findsOneWidget);

        // 설정: 끝까지 내려 봄
        if (find.byKey(const Key('settings')).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const Key('settings')));
          await tester.pumpAndSettle();
        }
        await tester.scrollUntilVisible(
          find.byKey(const Key('openLog')),
          200,
          scrollable: find
              .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('textSize')), findsOneWidget);
        await app.reader.stop();
        await tester.pumpAndSettle();
      });
    }
  }

  testWidgets('화면 색·글자 크기를 바꾸면 바로 적용되고 저장됨', (tester) async {
    final (_, app) = await pumpApp(tester, width: 360, height: 740);
    expect(
      Theme.of(tester.element(find.byKey(const Key('play')))).brightness,
      Brightness.light,
    );

    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('textSize')), 200);
    await tester.tap(find.byKey(const Key('theme-dark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('textSize-1.3')));
    await tester.pumpAndSettle();
    expect(app.settings.theme, 'dark');
    expect(app.settings.textSize, 1.3);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byKey(const Key('play')));
    expect(Theme.of(ctx).brightness, Brightness.dark);
    expect(MediaQuery.textScalerOf(ctx).scale(10), closeTo(13, 0.001));
  });

  for (final engine in EngineKind.values) {
    testWidgets('휴대폰 세로, 글자 아주 크게: ${engine.name} 설정·읽기 사전·읽는 대로 보기', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(
        tester,
        width: 360,
        height: 740,
        prefs: {
          'tts.textSize': '1.5',
          'tts.engine': engine.name,
          'tts.gmStyle': 'custom',
        },
      );
      await tester.tap(find.byKey(const Key('settings')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('openLog')),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dictionary')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('preview')));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('휴대폰 가로에서도 글 입력 칸이 충분히 보임', (tester) async {
    await pumpApp(tester, width: 740, height: 336);
    final h = tester.getSize(find.byKey(const Key('text'))).height;
    expect(h, greaterThan(100));
  });

  testWidgets('태블릿 가로에서는 글 칸 너비를 760으로 줄여 가운데 둠', (tester) async {
    await pumpApp(tester, width: 1280, height: 752);
    final w = tester.getSize(find.byKey(const Key('readingColumn'))).width;
    expect(w, 760);
  });
}
