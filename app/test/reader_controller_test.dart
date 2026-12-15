import 'package:flutter_test/flutter_test.dart';
import 'package:ko_text/ko_text.dart';
import 'package:read_aloud/reader/reader_controller.dart';
import 'package:read_aloud/engines/speech_engine.dart';

import 'fake_engine.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  const text = '첫째 문장입니다. 둘째 문장은 조금 깁니다. 셋째로 끝납니다.';

  test('처음부터 끝까지 차례대로 읽고 요약을 남김', () async {
    final e = FakeEngine(autoComplete: true);
    final r = ReaderController(e);
    await r.setText(text);
    await r.play();
    for (var i = 0; i < 10; i++) {
      await settle();
    }
    expect(e.spoken.map((s) => s.trim()), [
      '첫째 문장입니다.',
      '둘째 문장은 조금 깁니다.',
      '셋째로 끝납니다.',
    ]);
    expect(r.state, ReaderState.idle);
    expect(r.lastRun, contains('끝까지 읽음: 3문장'));
    expect(r.wordEvents, 8);
  });

  test('단어 알림이 오면 문장 안 위치를 알려 줌', () async {
    final e = FakeEngine();
    final r = ReaderController(e);
    await r.setText(text);
    await r.play();
    e.sayWord('문장입니다');
    expect(r.index, 0);
    expect(r.word, (3, 8));
    e.finish();
    await settle();
    expect(r.index, 1);
    expect(r.word, isNull);
  });

  test('일시정지 후 이어 읽기는 마지막 단어부터 다시 읽음', () async {
    final e = FakeEngine();
    final r = ReaderController(e);
    await r.setText(text);
    await r.play();
    e.finish();
    await settle();
    e.sayWord('조금');
    await r.pause();
    await settle();
    expect(r.state, ReaderState.paused);
    expect(e.stops, 1);

    await r.play(); // 일시정지 중 재생 = 이어 읽기
    await settle();
    expect(e.spoken.last, '조금 깁니다. ');
    // 이어 읽은 부분의 위치도 원래 문장 기준으로 맞춤
    e.sayWord('깁니다');
    expect(r.word, (10, 13));

    // 한 번 더 멈추고 이어 읽기
    await r.pause();
    await r.resume();
    await settle();
    expect(e.spoken.last, '깁니다. ');

    // 단어 알림이 오기 전에 다시 멈춰도 같은 자리에서 이어 읽음
    await r.pause();
    await r.resume();
    await settle();
    expect(e.spoken.last, '깁니다. ');
  });

  test('단어 알림이 없으면 그 문장 처음부터 다시 읽음', () async {
    final e = FakeEngine();
    final r = ReaderController(e);
    await r.setText(text);
    await r.play(1);
    await r.pause();
    await r.resume();
    await settle();
    expect(e.spoken.map((s) => s.trim()).toList(), [
      '둘째 문장은 조금 깁니다.',
      '둘째 문장은 조금 깁니다.',
    ]);
  });

  test('누른 문장부터 읽고, 다음·이전 문장으로 옮김', () async {
    final e = FakeEngine();
    final r = ReaderController(e);
    await r.setText(text);
    await r.play(2);
    expect(e.spoken.last.trim(), '셋째로 끝납니다.');
    await r.previous();
    await settle();
    expect(r.index, 1);
    expect(e.spoken.last.trim(), '둘째 문장은 조금 깁니다.');
    await r.next();
    await settle();
    expect(r.index, 2);
  });

  test('시스템이 읽기를 끊으면 일시정지 상태로 바뀜', () async {
    final e = FakeEngine();
    final r = ReaderController(e);
    await r.setText(text);
    await r.play();
    e.sayWord('문장입니다');
    e.finish(SpeakEnd.cancelled);
    await settle();
    expect(r.state, ReaderState.paused);
    await r.resume();
    await settle();
    expect(e.spoken.last, '문장입니다. ');
  });

  test('오류가 나면 멈추고 기록에 남김', () async {
    final e = FakeEngine();
    final r = ReaderController(e);
    await r.setText(text);
    await r.play();
    e.finish(SpeakEnd.error);
    await settle();
    // 쉬는 상태로 두어서, 고친 뒤 이어 읽기를 누르면 그 문장부터.
    expect(r.state, ReaderState.paused);
    expect(r.logs.last, contains('오류'));
    expect(r.errorText, contains('다시 읽기'));
    await r.resume();
    expect(r.errorText, isNull);
    expect(e.spoken.last.trim(), '첫째 문장입니다.');
  });

  group('Azure·Gemini 같은 엔진', () {
    const para = '하나입니다. 둘[쉼]입니다. 셋입니다.\n\n넷째 문단입니다.';

    test('쉼 기호를 살려 문장 하나씩, 다음 문장을 미리 알려 줌', () async {
      final e = FakeCloudEngine();
      final r = ReaderController(e);
      await r.setText(para);
      await r.play();
      expect(e.spoken.single, '하나입니다.');
      expect(e.prepared.last, '둘$pauseMark입니다.');
      expect(r.indexEnd, 1);
      e.finish();
      await settle();
      expect(e.spoken.last, '둘$pauseMark입니다.');
      expect(r.sentences[1].text, isNot(contains(pauseMark)));
    });

    test('Gemini처럼 묶으면 같은 문단만 한 번에, 묶음을 함께 표시', () async {
      final e = FakeCloudEngine(group: 300);
      final r = ReaderController(e)..gap = const Duration(milliseconds: 400);
      await r.setText(para);
      await r.play();
      // 문장 사이 쉼 0.4초 → 짧은 쉼 기호로 잇기.
      expect(e.spoken.single, '하나입니다.$pauseMark둘$pauseMark입니다.$pauseMark셋입니다.');
      expect(e.prepared.last, '넷째 문단입니다.');
      expect((r.index, r.indexEnd), (0, 3));
      e.finish();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(e.spoken.last, '넷째 문단입니다.');
      expect((r.index, r.indexEnd), (3, 4));
      expect(e.prepared.last, isNull);
      expect(r.logs.any((l) => l.contains('문장 1~3/4 읽음')), isTrue);
    });

    test('묶음은 글자 수를 넘지 않게 나눔', () async {
      final e = FakeCloudEngine(group: 16);
      final r = ReaderController(e);
      await r.setText('가나다라마바. 사아자차카. 타파하.');
      expect(r.groupEnd(0), 2);
      expect(r.groupEnd(2), 3);
    });

    test('오류 안내를 보이고 쉬었다가, 이어 읽기는 그 묶음 처음부터', () async {
      final e = FakeCloudEngine(group: 300)..error = 'Gemini 요청 한도에 걸렸어요.';
      final r = ReaderController(e);
      await r.setText(para);
      await r.play(3);
      e.finish(SpeakEnd.error);
      await settle();
      expect(r.state, ReaderState.paused);
      expect(r.errorText, 'Gemini 요청 한도에 걸렸어요.');
      await r.resume();
      expect(e.spoken.last, '넷째 문단입니다.');
    });

    test('다음 버튼은 묶음 다음 문장으로', () async {
      final e = FakeCloudEngine(group: 300);
      final r = ReaderController(e);
      await r.setText(para);
      await r.play();
      await r.next();
      expect(r.index, 3);
      expect(e.spoken.last, '넷째 문단입니다.');
    });
  });

  test('정지하면 처음 상태로, 끝까지 읽은 뒤 재생하면 처음부터', () async {
    final e = FakeEngine(autoComplete: true);
    final r = ReaderController(e);
    await r.setText(text);
    await r.play();
    for (var i = 0; i < 10; i++) {
      await settle();
    }
    e.autoComplete = false;
    await r.play();
    expect(r.index, 0);
    expect(e.spoken.last.trim(), '첫째 문장입니다.');
    await r.stop();
    expect(r.state, ReaderState.idle);
  });

  test('숫자를 읽는 대로 바꿔 읽고, 끄면 원문대로 읽음', () async {
    final e = FakeEngine(autoComplete: true);
    final r = ReaderController(e);
    await r.setText('요금은 15,000원입니다. 사과 3개 [쉼] 배 2개.');
    expect(r.sentences.map((s) => s.text.trim()), [
      '요금은 만 오천 원입니다.',
      '사과 세 개 배 두 개.',
    ]);
    expect(r.originalSentences.first.text.trim(), '요금은 15,000원입니다.');
    await r.play();
    for (var i = 0; i < 10; i++) {
      await settle();
    }
    expect(e.spoken.first.trim(), '요금은 만 오천 원입니다.');

    await r.setReading(normalizeOn: false);
    expect(r.sentences.first.text.trim(), '요금은 15,000원입니다.');
    expect(r.sentences.last.text.trim(), '사과 3개 배 2개.');
  });

  test('읽기 사전을 바꾸면 읽는 글도 바뀜', () async {
    final r = ReaderController(FakeEngine());
    await r.setText('OCPP 서버');
    expect(r.sentences.single.text, '오씨피피 서버');
    await r.setReading(dict: 'OCPP=오시피피');
    expect(r.sentences.single.text, '오시피피 서버');
  });

  test('문장 사이 쉼: 쉬는 동안에는 다음 문장을 아직 읽지 않음', () async {
    final e = FakeEngine();
    final r = ReaderController(e)..gap = const Duration(milliseconds: 50);
    await r.setText(text);
    await r.play();
    await settle();
    e.finish();
    await settle();
    expect(e.spoken.length, 1, reason: '쉬는 중');
    expect(r.index, 1);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(e.spoken.length, 2);
    expect(e.spoken.last.trim(), '둘째 문장은 조금 깁니다.');
  });

  test('쉬는 동안 일시정지하면 다음 문장 처음부터 이어 읽음', () async {
    final e = FakeEngine();
    final r = ReaderController(e)..gap = const Duration(milliseconds: 50);
    await r.setText(text);
    await r.play();
    await settle();
    e.sayWord('문장입니다');
    e.finish();
    await settle();
    await r.pause();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(e.spoken.length, 1, reason: '일시정지 중에는 읽지 않음');
    await r.resume();
    await settle();
    expect(e.spoken.last.trim(), '둘째 문장은 조금 깁니다.');
  });

  test('읽는 단어를 원문 위치로 옮겨 알려 줌', () async {
    final e = FakeEngine();
    final r = ReaderController(e);
    await r.setText('요금은 15,000원입니다.');
    await r.play();
    await settle();
    expect(e.spoken.single, contains('만 오천'));
    e.sayWord('만 오천');
    final (s, t) = r.originalWord!;
    expect(r.originalSentences[0].text.substring(s, t), contains('15,000'));
    e.sayWord('입니다');
    final (s2, t2) = r.originalWord!;
    expect(r.originalSentences[0].text.substring(s2, t2), '입니다');
  });
}
