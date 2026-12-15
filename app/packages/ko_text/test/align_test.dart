import 'package:ko_text/ko_text.dart';
import 'package:test/test.dart';

/// 읽는 글의 [word] 위치를 원문 글자로 옮긴 결과.
String mapped(String original, String reading, String word) {
  final i = reading.indexOf(word);
  expect(i, isNonNegative, reason: '읽는 글에 "$word"가 없음: $reading');
  final (s, e) = OffsetMap.build(original, reading).map(i, i + word.length);
  return original.substring(s, e);
}

void main() {
  test('같은 글이면 같은 위치', () {
    const t = '안녕하세요. 반가워요.';
    expect(mapped(t, t, '반가워요'), '반가워요');
  });

  test('바뀐 숫자는 원문 숫자로 옮김', () {
    const o = '충전 요금은 15,000원입니다.';
    final r = readingText(o);
    expect(r, contains('만 오천'));
    expect(mapped(o, r, '만 오천'), contains('15,000'));
    expect(mapped(o, r, '요금은'), '요금은');
    expect(mapped(o, r, '입니다'), '입니다');
  });

  test('시각·단위', () {
    const o = '14:30에 50kW로 시작합니다.';
    final r = readingText(o);
    expect(mapped(o, r, '시작합니다'), '시작합니다');
    final (s, e) = OffsetMap.build(o, r).map(0, 3);
    expect(o.substring(s, e), startsWith('14'));
  });

  test('사전으로 바꾼 말', () {
    const o = 'OCPP 서버와 Wi-Fi 연결';
    final r = readingText(o, dict: defaultReadingDict);
    expect(mapped(o, r, '오씨피피'), 'OCPP');
    expect(mapped(o, r, '와이파이'), 'Wi-Fi');
    expect(mapped(o, r, '연결'), '연결');
  });

  test('쉼 표시를 지운 글', () {
    const o = '잠깐 [쉼] 다시 읽어요.';
    final r = stripPauses(readingText(o));
    expect(mapped(o, r, '다시'), '다시');
  });

  test('범위를 벗어나도 안전', () {
    final map = OffsetMap.build('가나다', '가나다라마');
    expect(map.map(10, 20), (3, 3));
    expect(OffsetMap.build('', '').map(0, 1), (0, 0));
    expect(OffsetMap.build('가나', '').map(0, 1), (0, 0));
  });
}
