/// 문장 나누기와 목소리 성별 추정.
///
/// 웹 페이지(web/index.html)의 split()·kind()를 그대로 옮긴 시험용 버전입니다.
/// 정식 이식(숫자 정규화 포함)은 다음 단계의 ko_text 패키지에서 합니다.
library;

class Sentence {
  const Sentence(this.text, {this.paragraphEnd = false});

  /// 읽을 문장. 끝의 공백까지 원문 그대로 둡니다.
  final String text;

  /// 이 문장 뒤에서 문단이 끝나는지.
  final bool paragraphEnd;

  @override
  String toString() => 'Sentence(${text.trim()}${paragraphEnd ? ' ¶' : ''})';
}

/// 140자보다 긴 문장은 다시 나눕니다(웹과 같은 규칙).
const int maxSentenceLength = 140;

final RegExp _sentenceRe =
    RegExp(r'''.*?[.!?…。]+["'”’)\]]*(?:\s+|$)|.+$''');

List<Sentence> splitSentences(String text) {
  final out = <Sentence>[];
  final paras = text.replaceAll('\r\n', '\n').split(RegExp(r'\n+'));
  for (var pi = 0; pi < paras.length; pi++) {
    final para = paras[pi];
    final parts = _sentenceRe
        .allMatches(para)
        .map((m) => m.group(0)!)
        .where((s) => s.isNotEmpty)
        .toList();
    for (var si = 0; si < parts.length; si++) {
      var rest = parts[si];
      while (rest.trim().length > maxSentenceLength) {
        var cut = _lastIndexOf(rest, ', ', 130);
        if (cut < 40) cut = _lastIndexOf(rest, ' ', 130);
        if (cut < 40) cut = 130;
        out.add(Sentence(rest.substring(0, cut + 1)));
        rest = rest.substring(cut + 1);
      }
      if (rest.trim().isNotEmpty) {
        out.add(Sentence(rest,
            paragraphEnd: si == parts.length - 1 && pi < paras.length - 1));
      }
    }
  }
  return out;
}

/// JS의 lastIndexOf(search, fromIndex)와 같게 동작.
int _lastIndexOf(String s, String search, int from) {
  final start = from < 0 ? 0 : (from > s.length ? s.length : from);
  return s.lastIndexOf(search, start);
}

final RegExp _female = RegExp(
    r'sunhi|heami|yuna|jian|suhyun|sora|seoyeon|google 한국의|한국어 ?[12]\b|x-kob|x-ism|female|여성|woman',
    caseSensitive: false);
final RegExp _male = RegExp(
    r'injoon|hyunsu|minsu|bongjin|gookmin|한국어 ?[34]\b|x-koc|x-kod|\bmale\b|남성|\bman\b',
    caseSensitive: false);

/// 'F'(여성), 'M'(남성), 'U'(모름). iOS는 gender 값을 직접 알려 줍니다.
String guessGender(String name, {String? gender}) {
  final g = gender?.toLowerCase();
  if (g == 'female') return 'F';
  if (g == 'male') return 'M';
  if (_female.hasMatch(name)) return 'F';
  if (_male.hasMatch(name)) return 'M';
  return 'U';
}
