// 웹과 같은 시험 문장(tests/fixtures/ko-normalize.json)을 Dart로 돌립니다.
import 'dart:convert';
import 'dart:io';

import 'package:ko_text/ko_text.dart';
import 'package:test/test.dart';

/// 저장소 맨 위의 tests/fixtures/ko-normalize.json (이 패키지는 app/packages/ko_text).
final File sharedFile = File('../../../tests/fixtures/ko-normalize.json');

void main() {
  final data = jsonDecode(sharedFile.readAsStringSync()) as Map<String, dynamic>;

  group('한자어 수사(sino)', () {
    for (final c in data['sino'] as List) {
      test('${c[0]} → ${c[1]}', () => expect(sino(c[0] as String), c[1]));
    }
  });

  group('고유어 수사(native)', () {
    for (final c in data['native'] as List) {
      test('${c[0]} → ${c[1]}', () => expect(native(c[0] as int), c[1]));
    }
  });

  group('문장 정규화', () {
    for (final c in (data['normalize'] as List).cast<Map<String, dynamic>>()) {
      final dict = c['dict'] as String?;
      test('${c['input']}${dict == null ? '' : ' (사전 $dict)'}', () {
        expect(normalize(c['input'] as String, dict: dict), c['expected']);
      });
    }
  });

  test('공용 시험 파일에 문장이 40개 넘게 있음', () {
    expect((data['normalize'] as List).length, greaterThan(40));
  });
}
