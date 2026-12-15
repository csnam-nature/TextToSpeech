import 'package:flutter_test/flutter_test.dart';
import 'package:ko_text/ko_text.dart';
import 'package:read_aloud/reader/sample_text.dart';

void main() {
  test('시험용 글은 약 2,000자이고 140자 넘는 문장이 없음', () {
    expect(longSampleText.length, inInclusiveRange(1800, 2200));
    final s = splitSentences(longSampleText);
    expect(s.length, greaterThan(30));
    expect(s.every((e) => e.text.trim().length <= maxSentenceLength), isTrue);
  });
}
