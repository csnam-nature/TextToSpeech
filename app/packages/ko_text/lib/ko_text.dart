/// 한국어 읽기 글 처리: 숫자·기호 읽기(정규화), 읽기 사전, 문장 나누기, 쉼 표시.
///
/// Flutter에 기대지 않는 순수 Dart 패키지라 PC에서 `dart test`로 바로 시험합니다.
library;

export 'src/align.dart';
export 'src/marks.dart';
export 'src/normalize.dart';
export 'src/sentences.dart';

import 'src/marks.dart';
import 'src/normalize.dart';

/// 웹의 say()와 같은 순서: 쉼 표시 → (켜져 있으면) 정규화.
String readingText(String text, {bool normalizeOn = true, String? dict}) {
  final t = markPauses(text);
  return normalizeOn ? normalize(t, dict: dict) : t;
}
