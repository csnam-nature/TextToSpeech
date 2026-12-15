// 웹 정규화로 뽑은 무작위 문장 600개(test/parity_cases.json)와 글자 하나까지 같은지 봅니다.
// 다시 만들기: 저장소 맨 위에서 node app/packages/ko_text/tool/make_parity.js
import 'dart:convert';
import 'dart:io';

import 'package:ko_text/ko_text.dart';
import 'package:test/test.dart';

void main() {
  final data = jsonDecode(File('test/parity_cases.json').readAsStringSync())
      as Map<String, dynamic>;
  final cases = (data['cases'] as List).cast<Map<String, dynamic>>();

  test('웹과 결과가 같음 (${cases.length}개)', () {
    final diffs = <String>[];
    for (final c in cases) {
      final got = normalize(c['input'] as String, dict: c['dict'] as String?);
      if (got != c['expected']) {
        diffs.add('입력: ${c['input']}\n  웹:   ${c['expected']}\n  Dart: $got');
      }
    }
    expect(diffs, isEmpty, reason: diffs.take(10).join('\n'));
  });
}
