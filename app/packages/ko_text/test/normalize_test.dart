import 'package:ko_text/ko_text.dart';
import 'package:test/test.dart';

void main() {
  test('정수 범위를 넘는 긴 숫자도 멈추지 않음', () {
    const big = '123456789012345678901234567890';
    expect(normalize('$big개'), isNotEmpty);
    expect(normalize('$big번째'), isNotEmpty);
    expect(normalize('$big번씩'), isNotEmpty);
    expect(sino(big), digits(big));
  });

  test('사전: 영문 단어는 낱말 단위로만 바꿈', () {
    const dict = 'app=앱';
    expect(normalize('app 설치', dict: dict), '앱 설치');
    expect(normalize('apple 설치', dict: dict), 'apple 설치');
  });

  test('사전: 긴 단어부터 바꿈', () {
    expect(normalize('Wi-Fi', dict: 'Wi=위\nWi-Fi=와이파이'), '와이파이');
  });

  test('대문자 약어 풀어 읽기를 끌 수 있음', () {
    expect(normalize('QR 코드', spellCaps: false), 'QR 코드');
  });

  test('readingText: 쉼 표시를 먼저 바꾸고 정규화', () {
    expect(readingText('3개 [쉼] 5개'), '세 개 $pauseMark 다섯 개');
    expect(readingText('3개', normalizeOn: false), '3개');
  });
}
