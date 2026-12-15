import 'package:ko_text/ko_text.dart';
import 'package:test/test.dart';

void main() {
  test('마침표·물음표·느낌표에서 나누고 문단 끝을 표시', () {
    final s = splitSentences('안녕하세요. 잘 지내요? 좋아요!\n두 번째 문단.');
    expect(s.map((e) => e.text.trim()),
        ['안녕하세요.', '잘 지내요?', '좋아요!', '두 번째 문단.']);
    expect(s.map((e) => e.paragraphEnd), [false, false, true, false]);
  });

  test('마침표 없는 끝 문장도 남김', () {
    final s = splitSentences('첫 문장. 마침표 없음');
    expect(s.map((e) => e.text.trim()), ['첫 문장.', '마침표 없음']);
  });

  test('닫는 따옴표·괄호는 앞 문장에 붙임', () {
    final s = splitSentences('그가 "좋아요." 하고 말했다. (참고.) 끝.');
    expect(s.first.text.trim(), '그가 "좋아요."');
  });

  test('140자 넘는 문장은 쉼표나 띄어쓰기에서 다시 나눔', () {
    final long = List.filled(40, '가나다,').join(' ');
    final parts = splitSentences('$long.');
    expect(parts.length, greaterThan(1));
    for (final p in parts) {
      expect(p.text.trim().length, lessThanOrEqualTo(maxSentenceLength));
    }
    expect(parts.map((p) => p.text).join(), '$long.');
  });

  test('빈 줄과 공백만 있는 줄은 무시', () {
    expect(splitSentences('\n\n   \n'), isEmpty);
  });

  test('윈도 줄바꿈(CRLF)도 문단으로 나눔', () {
    final s = splitSentences('첫 문단.\r\n둘째 문단.');
    expect(s.map((e) => e.text.trim()), ['첫 문단.', '둘째 문단.']);
    expect(s.first.paragraphEnd, isTrue);
  });

  test('쉼 표시: [쉼]·[긴 쉼]을 기호로 바꾸고 되돌림', () {
    final m = markPauses('하나 [쉼] 둘 [ 긴  쉼 ] 셋');
    expect(m, '하나 $pauseMark 둘 $longPauseMark 셋');
    expect(unmarkPauses(m), '하나 [쉼] 둘 [긴 쉼] 셋');
    expect(stripPauses(m), '하나 둘 셋');
  });

  test('목소리 성별 추정', () {
    expect(guessGender('ko-kr-x-ism-local'), 'F');
    expect(guessGender('ko-kr-x-kod-network'), 'M');
    expect(guessGender('Microsoft InJoon Online (Natural)'), 'M');
    expect(guessGender('Google 한국의'), 'F');
    expect(guessGender('Yuna', gender: 'female'), 'F');
    expect(guessGender('Minsu', gender: 'male'), 'M');
    expect(guessGender('ko-kr-language'), 'U');
  });
}
