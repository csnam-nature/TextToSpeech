import 'package:flutter_test/flutter_test.dart';
import 'package:read_aloud/probe/sample_text.dart';
import 'package:read_aloud/probe/sentences.dart';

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

  test('시험용 글은 약 2,000자이고 140자 넘는 문장이 없음', () {
    expect(sampleText.length, inInclusiveRange(1800, 2200));
    final s = splitSentences(sampleText);
    expect(s.length, greaterThan(30));
    expect(s.every((e) => e.text.trim().length <= maxSentenceLength), isTrue);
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
